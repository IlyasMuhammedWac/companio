import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/features/chat/data/chat_repository.dart';

class ImageCreationState {
  final bool isLoading;
  final String? imageUrl;
  final String? error;
  final String prompt;
  final String selectedSize;
  final String selectedStyle;

  ImageCreationState({
    this.isLoading = false,
    this.imageUrl,
    this.error,
    this.prompt = '',
    this.selectedSize = 'Square',
    this.selectedStyle = 'Realistic',
  });

  ImageCreationState copyWith({
    bool? isLoading,
    String? imageUrl,
    String? error,
    String? prompt,
    String? selectedSize,
    String? selectedStyle,
  }) {
    return ImageCreationState(
      isLoading: isLoading ?? this.isLoading,
      imageUrl: imageUrl ?? this.imageUrl,
      error: error ?? this.error,
      prompt: prompt ?? this.prompt,
      selectedSize: selectedSize ?? this.selectedSize,
      selectedStyle: selectedStyle ?? this.selectedStyle,
    );
  }
}

class ImageCreationNotifier extends Notifier<ImageCreationState> {
  @override
  ImageCreationState build() {
    return ImageCreationState();
  }

  void setPrompt(String prompt) => state = state.copyWith(prompt: prompt);
  void setSize(String size) => state = state.copyWith(selectedSize: size);
  void setStyle(String style) => state = state.copyWith(selectedStyle: style);

  Future<void> generateImage() async {
    if (state.prompt.trim().isEmpty) {
      state = state.copyWith(error: 'Please enter a prompt');
      return;
    }

    state = state.copyWith(isLoading: true, error: null, imageUrl: null);

    final repository = ref.read(chatRepositoryProvider);
    final result = await repository.generateImage(
      prompt: state.prompt,
      size: state.selectedSize.toLowerCase(),
      style: state.selectedStyle.toLowerCase(),
    );

    if (result['success'] == true) {
      state = state.copyWith(isLoading: false, imageUrl: result['image_url']);
    } else {
      state = state.copyWith(
        isLoading: false,
        error: result['error'] ?? 'Unknown error occurred',
      );
    }
  }

  void reset() {
    state = ImageCreationState(
      prompt: state.prompt,
      selectedSize: state.selectedSize,
      selectedStyle: state.selectedStyle,
    );
  }
}

final imageCreationProvider =
    NotifierProvider<ImageCreationNotifier, ImageCreationState>(() {
      return ImageCreationNotifier();
    });
