import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:mobile_app/core/widgets/premium_background.dart';
import 'package:mobile_app/features/chat/domain/message.dart';
import 'package:mobile_app/features/chat/presentation/chat_notifier.dart';
import 'package:mobile_app/features/profile/presentation/profile_notifier.dart';
import 'package:permission_handler/permission_handler.dart';

class VideoCallScreen extends ConsumerStatefulWidget {
  const VideoCallScreen({super.key});

  @override
  ConsumerState<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends ConsumerState<VideoCallScreen>
    with SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  late AnimationController _pulseController;
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  bool _isProcessing = false;
  String _userFeeling = "Observing...";
  Timer? _feelingThrottle;
  Timer? _visionTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    final frontCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _cameraController = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    try {
      // Check permissions first
      await [Permission.camera, Permission.microphone].request();

      await _cameraController!.initialize();
      if (!mounted) return;

      // START ROBUST VISION LOOP
      // instead of raw stream which crashes on some hardware (OnePlus/Oppo)
      // we use a snapshot approach which is 100% compatible.
      _startVisionLoop();

      // Proactive Greeting: Trigger the AI to say hello when call starts
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          ref
              .read(chatProvider.notifier)
              .sendMessage(
                "Greeting: User just joined the video call. Say hello and mention you're happy to see them.",
                isContextOnly:
                    true, // Don't show this technical prompt in the UI
              );
        }
      });

      setState(() {});
    } catch (e) {
      debugPrint("Camera Error: $e");
    }
  }

  void _startVisionLoop() {
    _visionTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      final chatState = ref.read(chatProvider);
      if (_isProcessing ||
          !mounted ||
          _cameraController == null ||
          !_cameraController!.value.isInitialized ||
          chatState.isListening ||
          chatState.isAiTalking) {
        // Pause vision while AI talks or listens to avoid hardware lock
        return;
      }
      _analyzeCurrentFrame();
    });
  }

  Future<void> _analyzeCurrentFrame() async {
    _isProcessing = true;
    XFile? file;
    try {
      file = await _cameraController!.takePicture();
      final inputImage = InputImage.fromFilePath(file.path);

      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isNotEmpty && mounted) {
        final face = faces.first;
        final smileProb = face.smilingProbability ?? 0.0;
        final leftEyeOpen = face.leftEyeOpenProbability ?? 1.0;
        final rightEyeOpen = face.rightEyeOpenProbability ?? 1.0;

        String newFeeling = "Curious";
        if (smileProb > 0.7) {
          newFeeling = "Happy & Glowing";
        } else if (smileProb < 0.1 &&
            (leftEyeOpen < 0.5 || rightEyeOpen < 0.5)) {
          newFeeling = "Thoughtful";
        } else if (smileProb < 0.3) {
          newFeeling = "Calm";
        }

        if (newFeeling != _userFeeling) {
          setState(() => _userFeeling = newFeeling);
          _updateAIPersonality(newFeeling);
        }
      }
    } catch (e) {
      debugPrint("Vision Analysis Error: $e");
    } finally {
      // Clean up the file to avoid filling up storage
      if (file != null) {
        final f = File(file.path);
        if (await f.exists()) await f.delete();
      }
      _isProcessing = false;
    }
  }

  void _updateAIPersonality(String feeling) {
    _feelingThrottle?.cancel();
    _feelingThrottle = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;

      // Send as context so it doesn't clutter history bubbles but the AI sees it
      final aiMsg =
          "Observation: User looks $feeling right now. React naturally.";
      ref.read(chatProvider.notifier).sendMessage(aiMsg, isContextOnly: true);
      debugPrint("🤖 AI Reacting to emotion: $feeling");
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _visionTimer?.cancel();
    _cameraController?.dispose();
    _faceDetector.close();
    _feelingThrottle?.cancel();
    ref.read(chatProvider.notifier).stopAudio();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(profileProvider);
    final chatState = ref.watch(chatProvider);

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final lastAiMessage = chatState.messages.isNotEmpty
        ? chatState.messages
              .lastWhere(
                (m) => !m.isUser,
                orElse: () => ChatMessage(text: "", isUser: false),
              )
              .text
        : "Connecting to ${profileState.aiName}...";

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          const StandardPremiumBackground(),

          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  profileState.aiName.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    letterSpacing: 8,
                  ),
                ),
                const SizedBox(height: 40),
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final isBusy = chatState.isLoading || chatState.isAiTalking;
                    final pulseValue = isBusy ? _pulseController.value : 0.0;

                    return Hero(
                      tag: 'orb',
                      child: Container(
                        width: 300 + (pulseValue * 40),
                        height: 300 + (pulseValue * 40),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withValues(
                                alpha: 0.2 + (pulseValue * 0.2),
                              ),
                              blurRadius: 100 + (pulseValue * 50),
                              spreadRadius: 20 + (pulseValue * 30),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Container(
                            width: 200 + (pulseValue * 20),
                            height: 200 + (pulseValue * 20),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Colors.white.withValues(
                                    alpha: 0.9 + (pulseValue * 0.1),
                                  ),
                                  Colors.blue.withValues(
                                    alpha: 0.6 + (pulseValue * 0.2),
                                  ),
                                  Colors.blue.withValues(alpha: 0.3),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 60),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    lastAiMessage,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  "[ $_userFeeling ]",
                  style: GoogleFonts.outfit(
                    color: Colors.white38,
                    fontSize: 14,
                    letterSpacing: 2,
                  ),
                ),
                if (chatState.transcription.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      chatState.transcription,
                      style: GoogleFonts.outfit(
                        color: Colors.white70,
                        fontSize: 16,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          Positioned(
            top: 60,
            right: 20,
            child: Container(
              width: 100,
              height: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 10),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: CameraPreview(_cameraController!),
              ),
            ),
          ),

          Positioned(
            bottom: 60,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CallActionBtn(
                  icon: chatState.isListening
                      ? Icons.mic_off_rounded
                      : Icons.mic_rounded,
                  color: chatState.isListening
                      ? Colors.blueAccent
                      : Colors.black54,
                  onTap: () {
                    if (chatState.isListening) {
                      ref.read(chatProvider.notifier).stopListening();
                    } else {
                      // Pass the current detected emotion to the AI
                      ref
                          .read(chatProvider.notifier)
                          .startListening(
                            contextMetadata: {'detected_emotion': _userFeeling},
                          );
                    }
                  },
                ),
                const SizedBox(width: 40),
                _CallActionBtn(
                  icon: Icons.call_end_rounded,
                  color: Colors.redAccent.withValues(alpha: 0.8),
                  onTap: () => Navigator.pop(context),
                ),
                const SizedBox(width: 40),
                _CallActionBtn(
                  icon: Icons.videocam_rounded,
                  color: Colors.black54,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CallActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CallActionBtn({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Icon(icon, color: Colors.white, size: 28),
      ),
    );
  }
}
