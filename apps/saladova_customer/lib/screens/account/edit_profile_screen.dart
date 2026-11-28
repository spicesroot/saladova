import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../services/customer_session_service.dart';
import '../entry/phone_login_screen.dart';

/// Edit Customer Profile screen wired directly to `PATCH /api/v1/auth/customer/profile`.
class EditProfileScreen extends StatefulWidget {
  final CustomerSessionManager sessionManager;

  const EditProfileScreen({
    super.key,
    required this.sessionManager,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late String _selectedGoal;
  bool _isSaving = false;
  String? _errorMessage;

  static const List<Map<String, String>> _wellnessGoals = [
    {'code': 'EVERYDAY_WELLNESS', 'label': 'Everyday Wellness'},
    {'code': 'PROTEIN_FOCUS', 'label': 'Protein Focus'},
    {'code': 'LIGHTER_MEALS', 'label': 'Lighter Meals'},
    {'code': 'FIBRE_FOCUS', 'label': 'Fibre Focus'},
    {'code': 'PLANT_POWERED', 'label': 'Plant Powered'},
    {'code': 'BALANCED_EATING', 'label': 'Balanced Eating'},
    {'code': 'WEIGHT_MANAGEMENT', 'label': 'Weight Management'},
    {'code': 'MY_OWN_CHOICE', 'label': 'My Own Choice'},
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.sessionManager.profile;
    _nameController = TextEditingController(text: p?.fullName ?? '');
    _emailController = TextEditingController(text: p?.email ?? '');
    _selectedGoal = p?.wellnessGoal ?? 'EVERYDAY_WELLNESS';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await widget.sessionManager.updateProfile(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        wellnessGoal: _selectedGoal,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.brandPurple,
          content: Text('Profile updated successfully.'),
        ),
      );
      Navigator.of(context).pop(true);
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not update profile right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.sessionManager.profile?.phone ?? '';

    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: AppColors.pureWhite,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 19,
                color: AppColors.darkCharcoal,
              ),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: const Text(
          'Edit Profile',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AppColors.error,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],

                    const Text(
                      'REGISTERED MOBILE NUMBER',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F6FB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_iphone_rounded,
                            size: 18,
                            color: AppColors.brandPurple,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              phone.isNotEmpty ? phone : 'Not signed in',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.electricLime.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'VERIFIED',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),
                    const Text(
                      'FULL NAME *',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Enter your full name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (val) {
                        final clean = (val ?? '').trim();
                        if (clean.isEmpty) {
                          return 'Please enter your full name.';
                        }
                        if (clean.length < 2) {
                          return 'Name must be at least 2 characters.';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 18),
                    const Text(
                      'EMAIL ADDRESS',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        hintText: 'you@example.com (optional)',
                        prefixIcon: Icon(Icons.mail_outline_rounded),
                      ),
                      validator: (val) {
                        final clean = (val ?? '').trim();
                        if (clean.isEmpty) return null;
                        final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                        if (!regex.hasMatch(clean)) {
                          return 'Please enter a valid email address.';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 22),
                    const Text(
                      'WELLNESS GOAL',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _wellnessGoals.map((goal) {
                        final code = goal['code']!;
                        final selected = _selectedGoal == code;
                        return ChoiceChip(
                          label: Text(
                            goal['label']!,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? AppColors.pureWhite
                                  : AppColors.darkCharcoal,
                            ),
                          ),
                          selected: selected,
                          selectedColor: AppColors.brandPurple,
                          backgroundColor: const Color(0xFFF6F4FA),
                          side: BorderSide(
                            color: selected
                                ? AppColors.brandPurple
                                : AppColors.borderSubtle,
                          ),
                          onSelected: (_) {
                            setState(() => _selectedGoal = code);
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 28),
                    SaladovaPrimaryButton(
                      label: _isSaving ? 'Saving...' : 'Save Changes',
                      isLoading: _isSaving,
                      fullWidth: true,
                      onPressed: widget.sessionManager.hasAuthenticatedSession
                          ? _save
                          : () {
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute<void>(
                                  builder: (_) => const PhoneLoginScreen(),
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
