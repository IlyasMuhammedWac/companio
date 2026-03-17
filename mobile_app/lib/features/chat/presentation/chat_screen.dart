import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_app/core/widgets/premium_background.dart';
import 'package:mobile_app/features/chat/domain/message.dart';
import 'package:mobile_app/features/chat/presentation/chat_notifier.dart';
import 'package:mobile_app/features/profile/presentation/profile_notifier.dart';
import 'package:mobile_app/features/video_call/presentation/video_call_screen.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _showOrb = false;
  bool _isVoiceMode = false; // NEW: Toggle between Chat and Voice focusing UI

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    // Scroll to bottom after the first build is complete
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final profileState = ref.watch(profileProvider);

    // Auto-scroll when new messages arrive or loading state changes
    ref.listen(chatProvider, (previous, next) {
      final wasLoading = previous?.isLoading ?? false;
      final isNowLoading = next.isLoading;
      final messageCountChanged =
          next.messages.length != previous?.messages.length;

      // Also scroll if we just finished initial loading
      final finishedInitialLoad =
          wasLoading && !isNowLoading && next.messages.isNotEmpty;

      final lastMessageTextUpdated =
          (previous?.messages.isNotEmpty == true &&
          next.messages.isNotEmpty &&
          previous!.messages.last.text != next.messages.last.text);

      if (messageCountChanged ||
          (isNowLoading && !wasLoading) ||
          finishedInitialLoad ||
          lastMessageTextUpdated) {
        Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        children: [
          const StandardPremiumBackground(),
          GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SafeArea(
              child: Column(
                children: [
                  _ChatAppBar(aiName: profileState.aiName),

                  // Toggle between Visual Orb and Chat History
                  Expanded(
                    child: Stack(
                      children: [
                        // Message List (Glass Bubbles) - Crossfade between list and voice focus
                        AnimatedOpacity(
                          opacity: _isVoiceMode ? 0.0 : 1.0,
                          duration: const Duration(milliseconds: 400),
                          child: IgnorePointer(
                            ignoring: _isVoiceMode,
                            child:
                                chatState.messages.isEmpty &&
                                    !chatState.isLoading
                                ? const _EmptyChatView()
                                : ListView.builder(
                                    controller: _scrollController,
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      20,
                                      20,
                                      100,
                                    ),
                                    itemCount: chatState.isLoading
                                        ? chatState.messages.length + 1
                                        : chatState.messages.length,
                                    itemBuilder: (context, index) {
                                      if (index == chatState.messages.length) {
                                        return const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: _PremiumThinkingLoader(),
                                          ),
                                        );
                                      }
                                      final message = chatState.messages[index];
                                      return _MessageBubble(message: message);
                                    },
                                  ),
                          ),
                        ),

                        // IMMERSIVE VOICE MODE UI
                        if (_isVoiceMode || chatState.isListening)
                          Positioned.fill(
                            child: _VoiceModeOverlay(
                              isListening: chatState.isListening,
                              transcription: chatState.transcription,
                              mood: chatState.activeMood,
                              onClose: () =>
                                  setState(() => _isVoiceMode = false),
                            ),
                          ),

                        // Floating Orb Overlay (Minimal version for Text Mode)
                        if (_showOrb &&
                            !_isVoiceMode &&
                            !chatState.isListening &&
                            !chatState.isLoading &&
                            MediaQuery.of(context).viewInsets.bottom == 0)
                          Positioned(
                            bottom: 20,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Hero(
                                tag: 'orb',
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _isVoiceMode = true),
                                  onDoubleTap: () =>
                                      setState(() => _showOrb = false),
                                  child: Transform.scale(
                                    scale: 0.6, // Smaller in list mode
                                    child: _GlowingOrb(
                                      asset: 'assets/images/glowing_orb.png',
                                      isListening: false,
                                      mood: chatState.activeMood,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Bottom Interaction Area
                  _PremiumChatInput(
                    isListening: chatState.isListening,
                    transcription: chatState.transcription,
                    onMicTap: () {
                      setState(() => _isVoiceMode = true);
                      ref.read(chatProvider.notifier).startListening();
                    },
                    onTextSubmit: (text) =>
                        ref.read(chatProvider.notifier).sendMessage(text),
                    onToggleOrb: () => setState(() => _showOrb = !_showOrb),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatAppBar extends StatelessWidget {
  final String aiName;
  const _ChatAppBar({required this.aiName});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
              ),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                aiName,
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF22C55E),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Always here',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.white38,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const VideoCallScreen()),
            ),
            icon: const Icon(
              Icons.videocam_rounded,
              color: Color(0xFF3B82F6),
              size: 24,
            ),
            tooltip: 'Video Call',
          ),
          Consumer(
            builder: (context, ref, child) {
              final isVoice = ref.watch(
                chatProvider.select((s) => s.isVoiceEnabled),
              );
              return IconButton(
                onPressed: () => ref.read(chatProvider.notifier).toggleVoice(),
                icon: Icon(
                  isVoice ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: isVoice ? const Color(0xFF3B82F6) : Colors.white24,
                ),
                tooltip: isVoice ? 'Mute Voice' : 'Unmute Voice',
              );
            },
          ),
        ],
      ),
    );
  }
}

class _VoiceModeOverlay extends StatelessWidget {
  final bool isListening;
  final String transcription;
  final String mood;
  final VoidCallback onClose;

  const _VoiceModeOverlay({
    required this.isListening,
    required this.transcription,
    required this.mood,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onClose,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        color: Colors.black.withValues(alpha: 0.1), // Dim background slightly
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Close button for voice mode
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                onPressed: onClose,
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white30,
                  size: 28,
                ),
              ),
            ),
            const Spacer(),

            // Large Focused Orb
            Hero(
              tag: 'orb',
              child: _GlowingOrb(
                asset: 'assets/images/glowing_orb.png',
                isListening: isListening,
                mood: mood,
                size: 260,
              ),
            ),

            const SizedBox(height: 60),

            // Live Transcription area
            Container(
              height: 120,
              alignment: Alignment.center,
              child: Text(
                isListening
                    ? (transcription.isEmpty ? 'Listening...' : transcription)
                    : '',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Status tag
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: (isListening ? Colors.redAccent : Colors.blueAccent)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: (isListening ? Colors.redAccent : Colors.blueAccent)
                      .withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isListening
                        ? Icons.mic_rounded
                        : Icons.auto_awesome_rounded,
                    size: 14,
                    color: isListening ? Colors.redAccent : Colors.blueAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isListening ? 'Listening' : 'Thinking',
                    style: GoogleFonts.outfit(
                      color: isListening ? Colors.redAccent : Colors.blueAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(flex: 2),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.text.trim().isEmpty) return const SizedBox.shrink();

    final isUser = message.isUser;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFF3B82F6).withValues(alpha: 0.95)
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(24),
                  topRight: const Radius.circular(24),
                  bottomLeft: Radius.circular(isUser ? 24 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 24),
                ),
                border: Border.all(
                  color: isUser
                      ? Colors.white.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.1),
                ),
                boxShadow: [
                  if (isUser)
                    BoxShadow(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.2),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    )
                  else
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                ],
              ),
              child: Text(
                message.text,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 16,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class _PremiumChatInput extends StatefulWidget {
  final bool isListening;
  final String transcription;
  final VoidCallback onMicTap;
  final Function(String) onTextSubmit;
  final VoidCallback onToggleOrb;

  const _PremiumChatInput({
    required this.isListening,
    required this.transcription,
    required this.onMicTap,
    required this.onTextSubmit,
    required this.onToggleOrb,
  });

  @override
  State<_PremiumChatInput> createState() => _PremiumChatInputState();
}

class _PremiumChatInputState extends State<_PremiumChatInput> {
  final TextEditingController _controller = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final hasTextNow = _controller.text.trim().isNotEmpty;
      if (hasTextNow != _hasText) {
        setState(() => _hasText = hasTextNow);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            const Color(0xFF0F172A).withValues(alpha: 0.8),
          ],
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: GoogleFonts.outfit(color: Colors.white),
                      maxLines: 5,
                      minLines: 1,
                      decoration: InputDecoration(
                        hintText: widget.isListening
                            ? 'Listening...'
                            : 'Message...',
                        hintStyle: GoogleFonts.outfit(color: Colors.white24),
                        border: InputBorder.none,
                      ),
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          widget.onTextSubmit(val);
                          _controller.clear();
                        }
                      },
                    ),
                  ),
                  if (!widget.isListening)
                    IconButton(
                      onPressed: () {
                        if (_controller.text.trim().isNotEmpty) {
                          widget.onTextSubmit(_controller.text);
                          _controller.clear();
                        }
                      },
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Color(0xFF3B82F6),
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!widget.isListening)
            AnimatedScale(
              scale: _hasText ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: _hasText
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: GestureDetector(
                        onTap: widget.onMicTap,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF3B82F6,
                                ).withValues(alpha: 0.4),
                                blurRadius: 15,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(Icons.mic_rounded, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
            ),
          if (widget.isListening)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: GestureDetector(
                onTap: widget.onMicTap,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Colors.redAccent, Colors.pinkAccent],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.redAccent.withValues(alpha: 0.4),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(Icons.stop_rounded, color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PremiumThinkingLoader extends StatefulWidget {
  const _PremiumThinkingLoader();

  @override
  State<_PremiumThinkingLoader> createState() => _PremiumThinkingLoaderState();
}

class _PremiumThinkingLoaderState extends State<_PremiumThinkingLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: List.generate(3, (index) {
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final delay = index * 0.2;
                  final value = math.sin((_controller.value * math.pi) + delay);
                  return Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(
                        0xFF3B82F6,
                      ).withValues(alpha: 0.3 + (value.abs() * 0.7)),
                    ),
                  );
                },
              );
            }),
          ),
          const SizedBox(width: 16),
          Text(
            'Analyzing...',
            style: GoogleFonts.outfit(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowingOrb extends StatefulWidget {
  final String asset;
  final bool isListening;
  final String mood;
  final double size;

  const _GlowingOrb({
    required this.asset,
    required this.isListening,
    required this.mood,
    this.size = 200,
  });

  @override
  State<_GlowingOrb> createState() => _GlowingOrbState();
}

class _GlowingOrbState extends State<_GlowingOrb>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _liquidController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _liquidController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _liquidController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pulseController, _liquidController]),
      builder: (context, child) {
        final pulse = _pulseController.value;
        final liquid = _liquidController.value;
        final speed = widget.isListening ? 2.5 : 1.0;

        // Dynamic Mood Colors
        Color moodColor;
        Color secondaryColor;
        switch (widget.mood) {
          case 'excited':
            moodColor = const Color(0xFFFACC15); // Yellow
            secondaryColor = const Color(0xFFFB923C); // Orange
            break;
          case 'thoughtful':
            moodColor = const Color(0xFF818CF8); // Indigo
            secondaryColor = const Color(0xFFC084FC); // Purple
            break;
          case 'supportive':
            moodColor = const Color(0xFF34D399); // Emerald
            secondaryColor = const Color(0xFF2DD4BF); // Teal
            break;
          case 'playful':
            moodColor = const Color(0xFFF472B6); // Pink
            secondaryColor = const Color(0xFFFB7185); // Rose
            break;
          case 'curious':
            moodColor = const Color(0xFF22D3EE); // Cyan
            secondaryColor = const Color(0xFF818CF8); // Indigo
            break;
          default:
            moodColor = const Color(0xFF3B82F6); // Blue (Happy/Default)
            secondaryColor = const Color(0xFF06B6D4); // Cyan
        }

        if (widget.isListening) {
          moodColor = const Color(0xFFF43F5E); // Red when listening
        }

        return Stack(
          alignment: Alignment.center,
          children: [
            // 1. OUTSIDE ROUND (Atmospheric Glow - Perfectly circular)
            Container(
              width: (widget.size * 1.1) + (pulse * 30),
              height: (widget.size * 1.1) + (pulse * 30),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: moodColor.withValues(alpha: 0.3),
                    blurRadius: 70,
                    spreadRadius: 5,
                  ),
                ],
              ),
            ),

            // 2. INSIDE ROUND (3D Sphere Body)
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.35, -0.35),
                  radius: 0.8,
                  colors: [
                    Colors.white.withValues(alpha: 0.15), // Specular light
                    Colors.black.withValues(alpha: 1.0), // Deep core
                  ],
                  stops: const [0.0, 0.7],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.8),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: ClipOval(
                child: Stack(
                  children: [
                    // Volumetric Fluid Layers
                    _LiquidInsideBlob(
                      color: moodColor.withValues(alpha: 0.8),
                      speed: speed,
                      liquid: liquid,
                      pulse: pulse,
                      offset: const Offset(0, 0),
                      size: widget.size * 0.95,
                    ),
                    _LiquidInsideBlob(
                      color: secondaryColor.withValues(alpha: 0.5),
                      speed: speed * 1.3,
                      liquid: liquid + 0.3,
                      pulse: pulse,
                      offset: const Offset(15, 15),
                      size: widget.size * 0.85,
                    ),

                    // Centered Nebula Asset with 3D Depth Mix
                    Center(
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.002) // Increased perspective
                          ..rotateX(math.sin(liquid * 6.28) * 0.15)
                          ..rotateY(math.cos(liquid * 6.28) * 0.15)
                          ..rotateZ(liquid * 6.28),
                        child: Opacity(
                          opacity: 0.6,
                          child: ShaderMask(
                            shaderCallback: (bounds) => RadialGradient(
                              colors: [
                                Colors.white,
                                Colors.white.withValues(alpha: 0.2),
                              ],
                              stops: const [0.4, 1.0],
                            ).createShader(bounds),
                            child: Image.asset(
                              widget.asset,
                              width: widget.size * 1.2,
                              height: widget.size * 1.2,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 3D Glass Shell Lighting
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.4, -0.4),
                          radius: 1.0,
                          colors: [
                            Colors.white.withValues(
                              alpha: 0.1,
                            ), // Top highlight
                            Colors.transparent, // Mid section
                            Colors.black.withValues(
                              alpha: 0.4,
                            ), // Bottom shadow
                          ],
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),

                    // Final Fresnel effect (inner edge rim light)
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Orbital Rings (Only in Voice Mode)
            if (widget.size > 220)
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Container(
                    width:
                        widget.size * (1.1 + (_pulseController.value * 0.15)),
                    height:
                        widget.size * (1.1 + (_pulseController.value * 0.15)),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: moodColor.withValues(
                          alpha: 0.1 * (1 - _pulseController.value),
                        ),
                        width: 1,
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _LiquidInsideBlob extends StatelessWidget {
  final Color color;
  final double speed;
  final double liquid;
  final double pulse;
  final Offset offset;
  final double size;

  const _LiquidInsideBlob({
    required this.color,
    required this.speed,
    required this.liquid,
    required this.pulse,
    required this.offset,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final dx = offset.dx + (40 * math.sin(liquid * speed * 6.28));
    final dy = offset.dy + (30 * math.cos(liquid * speed * 6.28));

    return Positioned(
      left: dx + 30,
      top: dy + 30,
      child: Transform.scale(
        scale: 1.0 + (pulse * 0.3),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color, color.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyChatView extends StatelessWidget {
  const _EmptyChatView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF3B82F6),
                size: 40,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'How can I help you today?',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Try asking about your schedule, brainstorming ideas, or just having a friendly conversation.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.4),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
