import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/onboarding_repository.dart';

class OnboardingState {
  final String name;
  final String gender;
  final List<String> hobbies;
  final bool isLoading;

  OnboardingState({
    this.name = '',
    this.gender = '',
    this.hobbies = const [],
    this.isLoading = false,
  });

  OnboardingState copyWith({
    String? name,
    String? gender,
    List<String>? hobbies,
    bool? isLoading,
  }) {
    return OnboardingState(
      name: name ?? this.name,
      gender: gender ?? this.gender,
      hobbies: hobbies ?? this.hobbies,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class OnboardingNotifier extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => OnboardingState();

  void setName(String name) => state = state.copyWith(name: name);
  void setGender(String gender) => state = state.copyWith(gender: gender);

  void toggleHobby(String hobby) {
    var hobbies = List<String>.from(state.hobbies);
    if (hobbies.contains(hobby)) {
      hobbies.remove(hobby);
    } else {
      hobbies.add(hobby);
    }
    state = state.copyWith(hobbies: hobbies);
  }

  Future<bool> submit() async {
    state = state.copyWith(isLoading: true);
    final repo = ref.read(onboardingRepositoryProvider);
    final success = await repo.onboard(
      name: state.name,
      gender: state.gender,
      hobbies: state.hobbies,
    );
    state = state.copyWith(isLoading: false);
    return success;
  }
}

final onboardingProvider =
    NotifierProvider<OnboardingNotifier, OnboardingState>(() {
      return OnboardingNotifier();
    });
