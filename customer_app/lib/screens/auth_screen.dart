import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../cart_provider.dart';
import '../app_localizations.dart';
import '../api_service.dart';
import '../theme.dart';
import '../models.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool isLoading = false;
  bool obscurePassword = true;

  // Dedicated Login Form Controllers
  final loginIdentifierCtrl = TextEditingController(text: 'rahul@example.com');
  final loginPwdCtrl = TextEditingController(text: 'user123');

  // Dedicated Registration Form Controllers
  final regNameCtrl = TextEditingController();
  final regEmailCtrl = TextEditingController();
  final regPhoneCtrl = TextEditingController();
  final regPwdCtrl = TextEditingController();
  final regAddressCtrl = TextEditingController();

  @override
  void dispose() {
    loginIdentifierCtrl.dispose();
    loginPwdCtrl.dispose();
    regNameCtrl.dispose();
    regEmailCtrl.dispose();
    regPhoneCtrl.dispose();
    regPwdCtrl.dispose();
    regAddressCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (isLogin) {
      if (loginIdentifierCtrl.text.trim().isEmpty || loginPwdCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your email/phone and password'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    } else {
      if (regNameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your full name'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      if (regEmailCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your email address'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      if (regPhoneCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your mobile number'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      if (regPwdCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please create a password (at least 6 characters)'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      if (regAddressCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your delivery address'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }

    setState(() => isLoading = true);
    User? user;
    try {
      if (isLogin) {
        user = await ApiService.login(loginIdentifierCtrl.text.trim(), loginPwdCtrl.text.trim());
      } else {
        user = await ApiService.register(
          regNameCtrl.text.trim(),
          regEmailCtrl.text.trim(),
          regPhoneCtrl.text.trim(),
          regPwdCtrl.text.trim(),
          regAddressCtrl.text.trim(),
        );
      }
    } catch (e) {
      debugPrint('Auth error: $e');
    }

    setState(() => isLoading = false);

    if (user != null && mounted) {
      context.read<CartProvider>().setUser(user);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isLogin ? 'Welcome back, ${user.name}!' : 'Account created! Welcome, ${user.name}!',
          ),
          backgroundColor: AppTheme.accent,
        ),
      );
    } else if (mounted) {
      final errorMsg = ApiService.lastAuthError ??
          (isLogin
              ? 'Invalid credentials. Please check email and password.'
              : 'Registration failed. User may already exist.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _quickDemoLogin() async {
    setState(() => isLoading = true);
    User? user;
    try {
      user = await ApiService.login('rahul@example.com', 'user123');
    } catch (e) {
      debugPrint('Demo login error: $e');
    }

    // Fallback offline mock user if backend is unavailable
    user ??= User(
      id: 'usr_demo_1',
      name: 'Rahul Sharma',
      email: 'rahul@example.com',
      phone: '+91 98765 43210',
      address: 'House no 10 sector 104, Metro Heights',
      role: 'Customer',
    );

    setState(() => isLoading = false);
    if (mounted) {
      context.read<CartProvider>().setUser(user);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Welcome back, ${user.name}! (Demo Mode)'),
          backgroundColor: AppTheme.accent,
        ),
      );
    }
  }

  void _showForgotPasswordSheet() {
    final identifierCtrl = TextEditingController(text: loginIdentifierCtrl.text.trim());
    final otpCtrl = TextEditingController();
    final newPwdCtrl = TextEditingController();
    int step = 1; // 1 = enter email/phone, 2 = enter OTP & new password
    bool busy = false;
    String? errorMsg;
    String? infoMsg;
    bool obscureNew = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppTheme.saffronSoft, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.lock_reset_rounded, color: AppTheme.strongSaffron, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        step == 1 ? 'Forgot Password' : 'Reset Password',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                step == 1
                    ? 'Enter your registered email or mobile number to receive a 6-digit verification code.'
                    : 'Enter the 6-digit code and choose a new password (min 6 characters).',
                style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              if (infoMsg != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.cardMintSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Text(infoMsg!, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.accent)),
                ),
              if (errorMsg != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(errorMsg!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.discountCoral)),
                ),
              if (step == 1) ...[
                TextField(
                  controller: identifierCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Registered Email or Mobile Number',
                    hintText: 'e.g. rahul@example.com or 9876543210',
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final idText = identifierCtrl.text.trim();
                            if (idText.isEmpty) {
                              setModalState(() => errorMsg = 'Please enter your email or mobile number.');
                              return;
                            }
                            setModalState(() {
                              busy = true;
                              errorMsg = null;
                            });
                            final res = await ApiService.sendForgotPasswordOtp(idText);
                            setModalState(() {
                              busy = false;
                              if (res['success'] == true) {
                                step = 2;
                                final demoOtp = (res['demoOtp'] ?? '').toString();
                                infoMsg = demoOtp.isNotEmpty
                                    ? 'Verification Code: $demoOtp (valid for 10 mins)'
                                    : 'Verification code sent! Check your registered contact.';
                              } else {
                                errorMsg = (res['error'] ?? 'Could not find account.').toString();
                              }
                            });
                          },
                    child: busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Send Verification Code'),
                  ),
                ),
              ] else ...[
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: '6-Digit Verification Code',
                    hintText: 'Enter 6-digit OTP',
                    prefixIcon: Icon(Icons.pin_outlined),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newPwdCtrl,
                  obscureText: obscureNew,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    hintText: 'At least 6 characters',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility, size: 20),
                      onPressed: () => setModalState(() => obscureNew = !obscureNew),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: busy
                        ? null
                        : () async {
                            if (otpCtrl.text.trim().length < 4 || newPwdCtrl.text.trim().length < 6) {
                              setModalState(() => errorMsg = 'Enter the 6-digit OTP and a password of at least 6 characters.');
                              return;
                            }
                            setModalState(() {
                              busy = true;
                              errorMsg = null;
                            });
                            final res = await ApiService.verifyResetPassword(
                              identifierCtrl.text.trim(),
                              otpCtrl.text.trim(),
                              newPwdCtrl.text.trim(),
                            );
                            if (res['success'] == true) {
                              loginIdentifierCtrl.text = identifierCtrl.text.trim();
                              loginPwdCtrl.text = newPwdCtrl.text.trim();
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Password reset successful! You can now sign in.'),
                                    backgroundColor: AppTheme.accent,
                                  ),
                                );
                              }
                            } else {
                              setModalState(() {
                                busy = false;
                                errorMsg = (res['error'] ?? 'Failed to reset password.').toString();
                              });
                            }
                          },
                    child: busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Reset Password'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _continueAsGuest() {
    context.read<CartProvider>().continueAsGuest();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Browsing as Guest. Welcome to DMR Kirana's!"),
        backgroundColor: Color(0xFF0C8CE9),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // AllBlink-style Clean White Brand Header (no heavy orange block)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(24, 30, 24, 10),
                      color: Colors.white,
                      child: Column(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: AppTheme.saffronSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(
                                  Icons.shopping_cart_rounded,
                                  size: 38,
                                  color: AppTheme.strongSaffron,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          RichText(
                            text: const TextSpan(
                              style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                              children: [
                                TextSpan(text: 'DMR ', style: TextStyle(color: AppTheme.textPrimary)),
                                TextSpan(text: "Kirana's", style: TextStyle(color: AppTheme.strongSaffron)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr('freshness_tagline'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          GestureDetector(
                            onTap: () => showLanguagePickerSheet(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTheme.saffronSoft,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppTheme.saffronBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.translate_rounded, size: 15, color: AppTheme.strongSaffron),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${AppLocalizations.getOption(context.watch<CartProvider>().languageCode).nativeName} ▾',
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDark),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Main Form Content
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Tab Switcher (Sign In vs Create Account)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => isLogin = true),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      decoration: BoxDecoration(
                                        color: isLogin ? Colors.white : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: isLogin
                                            ? [
                                                BoxShadow(
                                                  color: Colors.black.withOpacity(0.06),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ]
                                            : [],
                                      ),
                                      child: Text(
                                        'Sign In',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: isLogin ? FontWeight.w800 : FontWeight.w600,
                                          color: isLogin
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFF64748B),
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => isLogin = false),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      decoration: BoxDecoration(
                                        color: !isLogin ? Colors.white : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: !isLogin
                                            ? [
                                                BoxShadow(
                                                  color: Colors.black.withOpacity(0.06),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ]
                                            : [],
                                      ),
                                      child: Text(
                                        'Create Account',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: !isLogin ? FontWeight.w800 : FontWeight.w600,
                                          color: !isLogin
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFF64748B),
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Registration Fields
                          if (!isLogin) ...[
                            _buildInputField(
                              controller: regNameCtrl,
                              label: 'Full Name',
                              hint: 'e.g. Rahul Sharma',
                              icon: Icons.person_outline,
                            ),
                            const SizedBox(height: 12),
                            _buildInputField(
                              controller: regEmailCtrl,
                              label: 'Email Address',
                              hint: 'e.g. rahul@example.com',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 12),
                            _buildInputField(
                              controller: regPhoneCtrl,
                              label: 'Mobile Number',
                              hint: 'e.g. 9876543210',
                              icon: Icons.phone_android_outlined,
                              keyboardType: TextInputType.phone,
                            ),
                            const SizedBox(height: 12),
                            _buildInputField(
                              controller: regAddressCtrl,
                              label: 'Delivery Address',
                              hint: 'Flat, Street, Area / Sector',
                              icon: Icons.location_on_outlined,
                            ),
                            const SizedBox(height: 12),
                            _buildInputField(
                              controller: regPwdCtrl,
                              label: 'Create Password',
                              hint: '••••••••',
                              icon: Icons.lock_outline,
                              obscureText: obscurePassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscurePassword ? Icons.visibility_off : Icons.visibility,
                                  color: const Color(0xFF94A3B8),
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => obscurePassword = !obscurePassword),
                              ),
                            ),
                          ] else ...[
                            // Login Fields
                            _buildInputField(
                              controller: loginIdentifierCtrl,
                              label: 'Email or Mobile Number',
                              hint: 'rahul@example.com or 9876543210',
                              icon: Icons.alternate_email,
                            ),
                            const SizedBox(height: 12),
                            _buildInputField(
                              controller: loginPwdCtrl,
                              label: 'Password',
                              hint: '••••••••',
                              icon: Icons.lock_outline,
                              obscureText: obscurePassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscurePassword ? Icons.visibility_off : Icons.visibility,
                                  color: const Color(0xFF94A3B8),
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => obscurePassword = !obscurePassword),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _showForgotPasswordSheet,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  context.tr('forgot_password'),
                                  style: const TextStyle(
                                    color: AppTheme.strongSaffron,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 22),

                          // Submit Action Button
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : _submitLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.strongSaffron,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Text(
                                      isLogin ? 'Sign In' : 'Create Account & Start Shopping',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // One-Tap Demo Login Button
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFFDE68A), width: 1.5),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: isLoading ? null : _quickDemoLogin,
                                borderRadius: BorderRadius.circular(16),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.bolt_rounded, size: 20, color: Color(0xFFD97706)),
                                      SizedBox(width: 6),
                                      Text(
                                        '⚡ One-Tap Demo Login (Rahul Sharma)',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Divider with "or"
                          Row(
                            children: [
                              Expanded(child: Divider(color: Colors.grey.shade200)),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'OR',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: Colors.grey.shade200)),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Guest Browsing Option
                          TextButton(
                            onPressed: _continueAsGuest,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF0C8CE9),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Browse products as Guest',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_forward, size: 16),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Security Footer
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.verified_user_outlined, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 6),
                              Text(
                                '100% Safe & Secure Checkout',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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

  Widget _buildPerkChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.35)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: Colors.grey.shade400,
              fontSize: 13,
              fontWeight: FontWeight.normal,
            ),
            prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 20),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF0C8CE9), width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}
