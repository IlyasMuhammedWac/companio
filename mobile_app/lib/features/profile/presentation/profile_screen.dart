import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/core/widgets/aura_loader.dart';

import 'profile_notifier.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _aiNameController = TextEditingController();

  static const _hobbyOptions = [
    'Cooking',
    'Cycling',
    'Hiking',
    'Coding',
    'Music',
    'Traveling',
    'Gaming',
    'Reading',
    'Photography',
    'Dancing',
    'Art',
    'Fitness',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(profileProvider);
      _nameController.text = state.name;
      _aiNameController.text = state.aiName;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _aiNameController.dispose();
    super.dispose();
  }

  void _showAddHobbyDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Custom Hobby",
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "What do you enjoy?",
            hintStyle: TextStyle(color: Colors.white24),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "Cancel",
              style: TextStyle(color: Colors.white60),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final hobby = controller.text.trim();
              if (hobby.isNotEmpty) {
                ref.read(profileProvider.notifier).toggleHobby(hobby);
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
            ),
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text(
          'Customize Your Experience',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: state.isLoading
            ? const Center(child: AuraLoader(size: 80))
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionHeader(title: "Your Name"),
                    _CustomTextField(
                      controller: _nameController,
                      hint: "Enter your name...",
                      onChanged: (val) =>
                          ref.read(profileProvider.notifier).updateName(val),
                    ),
                    const SizedBox(height: 14),

                    _SectionHeader(title: "Companion Name"),
                    _CustomTextField(
                      controller: _aiNameController,
                      hint: "Give your AI a name...",
                      onChanged: (val) =>
                          ref.read(profileProvider.notifier).updateAiName(val),
                    ),
                    const SizedBox(height: 14),

                    _SectionHeader(title: "Your Identity"),
                    Row(
                      children: [
                        _GenderChip(
                          label: "Male",
                          selected: state.gender == 'male',
                          onTap: () => ref
                              .read(profileProvider.notifier)
                              .updateGender('male'),
                        ),
                        const SizedBox(width: 12),
                        _GenderChip(
                          label: "Female",
                          selected: state.gender == 'female',
                          onTap: () => ref
                              .read(profileProvider.notifier)
                              .updateGender('female'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    _SectionHeader(title: "Your Hobbies"),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ..._hobbyOptions.map((hobby) {
                          final isSelected = state.hobbies.contains(hobby);
                          return _HobbyChip(
                            label: hobby,
                            selected: isSelected,
                            onTap: () => ref
                                .read(profileProvider.notifier)
                                .toggleHobby(hobby),
                          );
                        }),
                        // Selected custom hobbies not in the default list
                        ...state.hobbies
                            .where((h) => !_hobbyOptions.contains(h))
                            .map((hobby) {
                              return _HobbyChip(
                                label: hobby,
                                selected: true,
                                onTap: () => ref
                                    .read(profileProvider.notifier)
                                    .toggleHobby(hobby),
                              );
                            }),
                        // Add Custom Hobby
                        GestureDetector(
                          onTap: _showAddHobbyDialog,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add,
                                  color: Colors.white60,
                                  size: 16,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  "Add custom",
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    _SectionHeader(title: "Settings"),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                      child: SwitchListTile(
                        title: const Text(
                          "Daily Reminders",
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                        subtitle: const Text(
                          "Luna will nudge you for our daily chat",
                          style: TextStyle(color: Colors.white38, fontSize: 13),
                        ),
                        value: state.remindersEnabled,
                        onChanged: (val) => ref
                            .read(profileProvider.notifier)
                            .toggleReminders(val),
                        activeThumbColor: const Color(0xFF3B82F6),
                      ),
                    ),

                    const SizedBox(height: 18),
                    Center(
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: state.isUpdating
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  final navigator = Navigator.of(context);

                                  final success = await ref
                                      .read(profileProvider.notifier)
                                      .saveProfile();

                                  if (success) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "Profile updated successfully! Luna will remember this.",
                                        ),
                                        backgroundColor: Color(0xFF3B82F6),
                                      ),
                                    );
                                    navigator.pop();
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3B82F6),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: state.isUpdating
                              ? const AuraLoader(size: 24)
                              : const Text(
                                  "Save Changes",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final Function(String) onChanged;

  const _CustomTextField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white24),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: InputBorder.none,
        ),
      ),
    );
  }
}

class _GenderChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GenderChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF3B82F6) : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? Colors.white24
                  : Colors.white.withValues(alpha: 0.05),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white60,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}

class _HobbyChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _HobbyChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF3B82F6) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected
                ? Colors.white24
                : Colors.white.withValues(alpha: 0.05),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white60,
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
