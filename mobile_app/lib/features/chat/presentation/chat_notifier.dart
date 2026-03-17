import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mobile_app/core/constants/api_constants.dart';
import 'package:mobile_app/features/chat/data/chat_repository.dart';
import 'package:mobile_app/features/chat/domain/message.dart';
import 'package:speech_to_text/speech_to_text.dart';

class ChatState {
  final List<ChatMessage> messages;
  final List<Map<String, dynamic>> sessions;
  final int? currentSessionId;
  final String activeMood;
  final bool isVoiceEnabled;
  final bool isListening;
  final String transcription;
  final bool isLoading;
  final bool isAiTalking;

  ChatState({
    required this.messages,
    this.sessions = const [],
    this.currentSessionId,
    this.activeMood = 'happy',
    this.isVoiceEnabled = true,
    this.isListening = false,
    this.transcription = '',
    this.isLoading = false,
    this.isAiTalking = false,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    List<Map<String, dynamic>>? sessions,
    int? currentSessionId,
    String? activeMood,
    bool? isVoiceEnabled,
    bool? isListening,
    String? transcription,
    bool? isLoading,
    bool? isAiTalking,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      sessions: sessions ?? this.sessions,
      currentSessionId: currentSessionId ?? this.currentSessionId,
      activeMood: activeMood ?? this.activeMood,
      isVoiceEnabled: isVoiceEnabled ?? this.isVoiceEnabled,
      isListening: isListening ?? this.isListening,
      transcription: transcription ?? this.transcription,
      isLoading: isLoading ?? this.isLoading,
      isAiTalking: isAiTalking ?? this.isAiTalking,
    );
  }
}

class ChatNotifier extends Notifier<ChatState> {
  final _player = AudioPlayer();
  final _speech = SpeechToText();

  @override
  ChatState build() {
    ref.onDispose(() {
      _player.dispose();
    });

    // Configure audio session for speech
    _initAudio();

    Future.microtask(() => initChat());
    return ChatState(messages: [], isLoading: true);
  }

  Future<void> _initAudio() async {
    try {
      final session = await AudioSession.instance;
      // Configure for Video Chat / Speakerphone
      await session.configure(
        AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.defaultToSpeaker |
              AVAudioSessionCategoryOptions.allowBluetooth,
          avAudioSessionMode: AVAudioSessionMode.videoChat,
          androidAudioAttributes: const AndroidAudioAttributes(
            contentType: AndroidAudioContentType.speech,
            usage: AndroidAudioUsage.voiceCommunication,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransient,
          androidWillPauseWhenDucked: true,
        ),
      );

      _player.processingStateStream.listen((state) {
        if (state == ProcessingState.completed ||
            state == ProcessingState.idle) {
          this.state = this.state.copyWith(isAiTalking: false);
        }
      });

      debugPrint("🔊 AudioSession optimized for Video Call (Speakerphone).");
    } catch (e) {
      debugPrint("AudioSession error: $e");
    }
  }

  Future<void> initChat() async {
    final repository = ref.read(chatRepositoryProvider);
    int retries = 0;

    while (retries < 3) {
      try {
        debugPrint("Initializing Session (Attempt ${retries + 1})...");
        final sessions = await repository.getSessions();

        if (sessions.isEmpty) {
          final newSession = await repository.createSession("First Chat");
          if (newSession != null) {
            state = state.copyWith(
              sessions: [newSession],
              currentSessionId: newSession['id'],
              messages: [],
              isLoading: false,
            );
            return;
          }
        } else {
          // If we have sessions, defaulting to the MOST RECENT one
          final firstSession = sessions.first;
          state = state.copyWith(
            sessions: sessions,
            currentSessionId: firstSession['id'],
            isLoading: true,
          );
          await loadHistory(firstSession['id']);
          return;
        }
      } catch (e) {
        debugPrint("Initialize Error: $e");
      }
      retries++;
      await Future.delayed(const Duration(seconds: 2));
    }

    state = state.copyWith(isLoading: false);
    debugPrint("Failed to initialize session after 3 attempts.");
  }

  Future<void> loadHistory(int sessionId) async {
    final repository = ref.read(chatRepositoryProvider);
    final history = await repository.getHistory(sessionId);
    state = state.copyWith(messages: history, isLoading: false);
  }

  Future<void> switchSession(int sessionId) async {
    state = state.copyWith(
      currentSessionId: sessionId,
      isLoading: true,
      messages: [],
    );
    await loadHistory(sessionId);
  }

  Future<void> startNewSession(String title) async {
    final repository = ref.read(chatRepositoryProvider);
    final newSession = await repository.createSession(title);
    if (newSession != null) {
      final updatedSessions = [newSession, ...state.sessions];
      state = state.copyWith(
        sessions: updatedSessions,
        currentSessionId: newSession['id'],
        messages: [],
        isLoading: false,
      );
    }
  }

  Future<void> clearChat() async {
    if (state.currentSessionId == null) return;
    state = state.copyWith(isLoading: true);
    final repository = ref.read(chatRepositoryProvider);
    final success = await repository.clearChat(state.currentSessionId!);
    if (success) {
      state = state.copyWith(messages: [], isLoading: false);
    } else {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> toggleVoice() async {
    final newState = !state.isVoiceEnabled;
    state = state.copyWith(isVoiceEnabled: newState);
    if (!newState) {
      await _player.stop();
    }
  }

  Future<void> stopAudio() async {
    if (_player.playing) {
      await _player.stop();
      state = state.copyWith(isLoading: false);
      debugPrint("🔊 Audio stopped and Thinking overlay hidden.");
    }
  }

  Future<void> _playAudio(String relativeUrl) async {
    if (!state.isVoiceEnabled) return;
    try {
      state = state.copyWith(isAiTalking: true);
      final fullUrl = "${ApiConstants.baseUrl}/$relativeUrl";
      debugPrint("🔊 Playing AI Voice: $fullUrl");
      await _player.setUrl(fullUrl);
      await _player.play();
    } catch (e) {
      state = state.copyWith(isAiTalking: false);
      debugPrint("🚨 Audio Playback Error: $e");
    }
  }

  Future<void> startListening({Map<String, String>? contextMetadata}) async {
    // Stop any AI speech immediately if user wants to talk
    await stopAudio();

    if (state.isListening || _speech.isListening) return;

    try {
      state = state.copyWith(
        isListening: true,
        transcription: 'Initializing...',
      );
      debugPrint("🎤 Initializing Speech Recognition...");
      bool available = await _speech.initialize(
        onStatus: (status) {
          debugPrint("🎤 Speech Status: $status");
          if (status == 'done' || status == 'notListening') {
            state = state.copyWith(isListening: false);
          }
        },
        onError: (errorNotification) {
          debugPrint("🚨 Speech Error: ${errorNotification.errorMsg}");
          state = state.copyWith(isListening: false);
        },
      );

      if (available) {
        debugPrint("🎤 Speech Available. Listening...");
        state = state.copyWith(isListening: true, transcription: '');

        // Use system default locale
        var systemLocale = await _speech.systemLocale();
        String? localeIdToUse = systemLocale?.localeId;
        debugPrint("🎤 Using System Locale: $localeIdToUse");

        debugPrint("🎤 Using Locale for recognition: $localeIdToUse");

        _speech.listen(
          onResult: (result) {
            state = state.copyWith(transcription: result.recognizedWords);
            if (result.finalResult && result.recognizedWords.isNotEmpty) {
              debugPrint("🎤 Final Result: ${result.recognizedWords}");
              sendMessage(
                result.recognizedWords,
                contextMetadata: contextMetadata,
              );
              stopListening();
            }
          },
          localeId: localeIdToUse,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 10),
          listenOptions: SpeechListenOptions(
            listenMode: ListenMode.dictation,
            partialResults: true,
            onDevice: false, // Don't force on-device to avoid language errors
            cancelOnError: false,
          ),
        );
      } else {
        debugPrint("❌ Speech Recognition not available on this device.");
        state = state.copyWith(
          isListening: true, // Keep overlay visible to show error
          transcription:
              "Speech recognition is not available or disabled on this device.",
        );
        // Automatically hide overlay after 3 seconds
        Future.delayed(const Duration(seconds: 3), () {
          if (state.transcription.contains("not available")) {
            state = state.copyWith(isListening: false);
          }
        });
      }
    } catch (e) {
      debugPrint("🚨 Speech Exception: $e");
      state = state.copyWith(isListening: false);
    }
  }

  Future<void> stopListening() async {
    _speech.stop();
    state = state.copyWith(isListening: false);
  }

  Future<void> sendMessage(
    String text, {
    Map<String, String>? contextMetadata,
    bool isContextOnly = false,
  }) async {
    if (text.trim().isEmpty) {
      debugPrint("SendMessage blocked: text empty");
      return;
    }

    // Stop listening immediately when processing a message
    stopListening();

    // Self-Healing: If sessionId is missing, try to re-init
    if (state.currentSessionId == null) {
      debugPrint("Session missing! Attempting to re-initialize...");
      await initChat();
      if (state.currentSessionId == null) {
        debugPrint("Error: Could not establish session with backend.");
        return;
      }
    }

    final repository = ref.read(chatRepositoryProvider);
    final sessionId = state.currentSessionId!;

    // Only add user message to UI if it's NOT just context
    if (!isContextOnly) {
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(text: text, isUser: true),
        ],
        isLoading: true, // This shows the "Analyzing..." pill
        transcription: '',
      );
    } else {
      // Just show thinking pulse for context changes
      state = state.copyWith(isLoading: true, transcription: '');
    }

    try {
      debugPrint("🚀 Streaming Request Started...");
      String fullResponseText = "";
      bool hasStartedStreaming = false;

      final resultStream = repository.sendMessageStream(
        text,
        sessionId,
        metadata: contextMetadata,
      );

      await for (final chunk in resultStream) {
        if (chunk.containsKey('text')) {
          fullResponseText += chunk['text'];

          if (!hasStartedStreaming) {
            hasStartedStreaming = true;
            // First chunk arrived! Hide loader and add the AI speaker bubble
            state = state.copyWith(
              isLoading: false,
              messages: [
                ...state.messages,
                ChatMessage(text: fullResponseText, isUser: false),
              ],
            );
          } else {
            // Update the existing AI message
            final updatedMessages = List<ChatMessage>.from(state.messages);
            updatedMessages[updatedMessages.length - 1] = ChatMessage(
              text: fullResponseText,
              isUser: false,
            );
            state = state.copyWith(messages: updatedMessages);
          }
        }

        if (chunk.containsKey('mood')) {
          state = state.copyWith(activeMood: chunk['mood']);
        }

        if (chunk.containsKey('audio_url')) {
          _playAudio(chunk['audio_url']);
        }
      }

      // Finishing up
      state = state.copyWith(isLoading: false);
    } catch (e) {
      debugPrint("🚨 Chat error: $e");
      // Update last message with error if it was empty
      if (state.messages.isNotEmpty && state.messages.last.text.isEmpty) {
        final updatedMessages = List<ChatMessage>.from(state.messages);
        updatedMessages[updatedMessages.length - 1] = ChatMessage(
          text: "Server error. Please try again.",
          isUser: false,
        );
        state = state.copyWith(messages: updatedMessages);
      }
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }
}

// Create the provider
final chatProvider = NotifierProvider<ChatNotifier, ChatState>(() {
  return ChatNotifier();
});
