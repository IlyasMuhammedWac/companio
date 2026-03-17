import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/profile_repository.dart';

class ProfileState {
  final String name;
  final String gender;
  final String aiName;
  final List<String> hobbies;
  final bool isLoading;
  final bool isUpdating;
  final bool remindersEnabled;

  ProfileState({
    this.name = '',
    this.gender = '',
    this.aiName = 'Luna',
    this.hobbies = const [],
    this.isLoading = false,
    this.isUpdating = false,
    this.remindersEnabled = true,
  });

  ProfileState copyWith({
    String? name,
    String? gender,
    String? aiName,
    List<String>? hobbies,
    bool? isLoading,
    bool? isUpdating,
    bool? remindersEnabled,
  }) {
    return ProfileState(
      name: name ?? this.name,
      gender: gender ?? this.gender,
      aiName: aiName ?? this.aiName,
      hobbies: hobbies ?? this.hobbies,
      isLoading: isLoading ?? this.isLoading,
      isUpdating: isUpdating ?? this.isUpdating,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    );
  }
}

class ProfileNotifier extends Notifier<ProfileState> {
  @override
  ProfileState build() {
    // Initial state should represent the 'loading' state if we're fetching data
    // We defer the async call to the next microtask to let 'build' finish first
    Future.microtask(() => loadProfile());
    return ProfileState(isLoading: true);
  }

  Future<void> loadProfile() async {
    final repo = ref.read(profileRepositoryProvider);
    final data = await repo.getProfile();

    if (data.isNotEmpty && data['onboarded'] == true) {
      state = state.copyWith(
        name: data['name'] ?? '',
        gender: data['gender'] ?? '',
        aiName: data['ai_name'] ?? 'Luna',
        hobbies: List<String>.from(data['hobbies'] ?? []),
        isLoading: false,
      );
    } else {
      state = state.copyWith(isLoading: false);
    }
  }

  void updateName(String name) => state = state.copyWith(name: name);
  void updateAiName(String aiName) => state = state.copyWith(aiName: aiName);
  void updateGender(String gender) => state = state.copyWith(gender: gender);

  void toggleReminders(bool enabled) {
    state = state.copyWith(remindersEnabled: enabled);
  }

  void toggleHobby(String hobby) {
    var hobbies = List<String>.from(state.hobbies);
    if (hobbies.contains(hobby)) {
      hobbies.remove(hobby);
    } else {
      hobbies.add(hobby);
    }
    state = state.copyWith(hobbies: hobbies);
  }

  Future<bool> saveProfile() async {
    state = state.copyWith(isUpdating: true);
    final repo = ref.read(profileRepositoryProvider);
    final success = await repo.updateProfile(
      name: state.name,
      gender: state.gender,
      aiName: state.aiName,
      hobbies: state.hobbies,
    );
    state = state.copyWith(isUpdating: false);
    return success;
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ProfileState>(() {
  return ProfileNotifier();
});
