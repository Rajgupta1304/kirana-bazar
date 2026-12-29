import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../cart_provider.dart';
import '../app_localizations.dart';
import '../api_service.dart';
import '../location_service.dart';
import '../theme.dart';
import '../models.dart';
import '../widgets/app_image.dart';
import '../widgets/wallet_sheet.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {

  Future<void> _pickAndUploadProfileImage(User user) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Update Profile Picture', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: AppTheme.strongSaffron),
                title: const Text('Take Photo with Camera'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: AppTheme.primaryDark),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    try {
      final picked = await picker.pickImage(source: source, maxWidth: 512, maxHeight: 512, imageQuality: 80);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final base64Str = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Updating profile image...'), duration: Duration(seconds: 1)),
        );
      }
      final updated = await ApiService.updateUser(user.id, profileImage: base64Str);
      if (mounted) {
        if (updated != null) {
          context.read<CartProvider>().updateUser(updated);
        } else {
          context.read<CartProvider>().updateProfileImage(base64Str);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated successfully!'), backgroundColor: AppTheme.accent),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update picture: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showMapLocationSelector(User user) {
    final customAddrCtrl = TextEditingController(text: user.address);
    bool isSaving = false;
    bool isDetecting = false;
    String? gpsInfo;
    String? gpsError;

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
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.my_location_rounded, color: AppTheme.accent, size: 22),
                      SizedBox(width: 8),
                      Text('Current Location & Address', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),

              // Real GPS Detection Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardMint,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isDetecting
                            ? null
                            : () async {
                                setModalState(() {
                                  isDetecting = true;
                                  gpsError = null;
                                  gpsInfo = null;
                                });
                                final result = await LocationService.fetchCurrentAddress();
                                if (result.needsLocationSettings) {
                                  await LocationService.openLocationSettings();
                                } else if (result.needsAppSettings) {
                                  await LocationService.openAppSettings();
                                }
                                setModalState(() {
                                  isDetecting = false;
                                  if (result.success) {
                                    customAddrCtrl.text = result.address;
                                    gpsInfo = result.lat != null && result.lng != null
                                        ? 'GPS Locked (${result.lat!.toStringAsFixed(4)}, ${result.lng!.toStringAsFixed(4)})'
                                        : 'Current location detected!';
                                  } else {
                                    gpsError = result.error ?? 'Could not detect current location.';
                                  }
                                });
                              },
                        icon: isDetecting
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.gps_fixed_rounded, size: 18),
                        label: Text(isDetecting ? 'Detecting GPS Location...' : 'Use Current GPS Location'),
                      ),
                    ),
                    if (gpsInfo != null) ...[
                      const SizedBox(height: 8),
                      Text(gpsInfo!, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.accent)),
                    ],
                    if (gpsError != null) ...[
                      const SizedBox(height: 8),
                      Text(gpsError!, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.discountCoral)),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 14),
              TextField(
                controller: customAddrCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Complete Delivery Address (Flat / House / Street / Area)',
                  prefixIcon: Icon(Icons.edit_location_alt_outlined, color: AppTheme.accent),
                ),
              ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final addr = customAddrCtrl.text.trim();
                          if (addr.isEmpty) {
                            setModalState(() => gpsError = 'Please detect or enter your delivery address.');
                            return;
                          }
                          setModalState(() => isSaving = true);
                          context.read<CartProvider>().setDeliveryAddress(addr);
                          if (!context.read<CartProvider>().isGuest) {
                            final updated = await ApiService.updateUser(user.id, address: addr);
                            if (updated != null && mounted) {
                              context.read<CartProvider>().updateUser(updated);
                            }
                          }
                          if (mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Current delivery address saved!'), backgroundColor: AppTheme.accent),
                            );
                          }
                        },
                  child: isSaving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save & Confirm Location', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditProfileDialog(User user) {
    final editNameCtrl = TextEditingController(text: user.name);
    final editPhoneCtrl = TextEditingController(text: user.phone);
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            top: 24,
            left: 24,
            right: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Edit Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: editNameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: editPhoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined)),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isSaving ? null : () async {
                    setModalState(() => isSaving = true);
                    final updated = await ApiService.updateUser(
                      user.id,
                      name: editNameCtrl.text.trim(),
                      phone: editPhoneCtrl.text.trim(),
                    );
                    if (updated != null && mounted) {
                      context.read<CartProvider>().updateUser(updated);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Profile updated!'), backgroundColor: AppTheme.accent),
                      );
                    } else {
                      setModalState(() => isSaving = false);
                      Navigator.pop(ctx);
                      // Fallback local update
                      context.read<CartProvider>().updateUser(
                        User(
                          id: user.id,
                          name: editNameCtrl.text.trim(),
                          phone: editPhoneCtrl.text.trim(),
                          email: user.email,
                          address: user.address,
                          role: user.role,
                        ),
                      );
                    }
                  },
                  child: isSaving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddressDialog(User user) {
    final addrCtrl = TextEditingController(text: user.address);
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            top: 24,
            left: 24,
            right: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Delivery Address', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showMapLocationSelector(user);
                  },
                  icon: const Icon(Icons.my_location, color: AppTheme.strongSaffron, size: 18),
                  label: const Text('📍 Select Location on Map / Use GPS', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppTheme.strongSaffron, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: addrCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Street, Building, Flat No & Pincode',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isSaving ? null : () async {
                    setModalState(() => isSaving = true);
                    final updated = await ApiService.updateUser(
                      user.id,
                      address: addrCtrl.text.trim(),
                    );
                    if (updated != null && mounted) {
                      context.read<CartProvider>().updateUser(updated);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Address updated!'), backgroundColor: AppTheme.accent),
                      );
                    } else {
                      setModalState(() => isSaving = false);
                      Navigator.pop(ctx);
                      context.read<CartProvider>().updateUser(
                        User(
                          id: user.id,
                          name: user.name,
                          phone: user.phone,
                          email: user.email,
                          address: addrCtrl.text.trim(),
                          role: user.role,
                        ),
                      );
                    }
                  },
                  child: isSaving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Update Delivery Address', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHelpSupportDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Customer Support & Help', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('We are available 24/7 for instant delivery queries.', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.phone_in_talk, color: AppTheme.accent),
              ),
              title: const Text('Call Helpline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('+91 99999 88888 • Instant Response'),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.email_outlined, color: Colors.blue),
              ),
              title: const Text('Email Support', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('support@kiranabazar.com'),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.chat_bubble_outline, color: Colors.amber),
              ),
              title: const Text('Live Chat with Support', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('Typical response in 2 mins'),
              onTap: () => Navigator.pop(ctx),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<CartProvider>().currentUser;

    if (user == null) {
      return const AuthScreen();
    }

    return _buildProfileView(user);
  }


  Widget _buildProfileView(User user) {
    final avatarLetter = user.name.isNotEmpty ? user.name[0].toUpperCase() : 'C';
    final walletBal = context.watch<CartProvider>().walletBalance;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  // AllBlink-style Clean White Profile Header Row
                  Row(
                    children: [
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: () => _pickAndUploadProfileImage(user),
                            child: Container(
                              width: 62,
                              height: 62,
                              decoration: BoxDecoration(
                                color: AppTheme.saffronSoft,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppTheme.saffronBorder, width: 1.5),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: user.profileImage.isNotEmpty
                                  ? AppImage(
                                      imageUrl: user.profileImage,
                                      width: 62,
                                      height: 62,
                                      fit: BoxFit.cover,
                                      errorWidget: Center(
                                        child: Text(
                                          avatarLetter,
                                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.strongSaffron),
                                        ),
                                      ),
                                    )
                                  : Center(
                                      child: Text(
                                        avatarLetter,
                                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.strongSaffron),
                                      ),
                                    ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: () => _pickAndUploadProfileImage(user),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppTheme.strongSaffron,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.8),
                                ),
                                child: const Icon(Icons.camera_alt, color: Colors.white, size: 11),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accent,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    user.phone.isNotEmpty ? user.phone : 'Verified Member',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _showEditProfileDialog(user),
                        icon: const Icon(Icons.edit_outlined, color: AppTheme.textSecondary, size: 20),
                        tooltip: 'Edit Profile',
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),
                  const Divider(height: 1, color: AppTheme.borderLight),
                  const SizedBox(height: 8),

                  // Clean AllBlink-style Menu Rows
                  _buildMenuItem(
                    icon: Icons.inventory_2_outlined,
                    title: context.tr('my_orders'),
                    subtitle: context.tr('orders_sub'),
                    onTap: () => context.read<CartProvider>().goToOrders(),
                  ),
                  _buildMenuItem(
                    icon: Icons.account_balance_wallet_outlined,
                    title: context.tr('my_wallet'),
                    subtitle: context.tr('wallet_sub'),
                    trailingBadge: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.cardMintSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Text(
                        '₹${walletBal.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.accent),
                      ),
                    ),
                    onTap: () => showKiranaWalletSheet(context),
                  ),
                  _buildMenuItem(
                    icon: Icons.translate_rounded,
                    title: context.tr('language'),
                    subtitle: context.tr('language_sub'),
                    trailingBadge: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.saffronSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.saffronBorder),
                      ),
                      child: Text(
                        AppLocalizations.getOption(context.watch<CartProvider>().languageCode).nativeName,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.strongSaffron),
                      ),
                    ),
                    onTap: () => showLanguagePickerSheet(context),
                  ),
                  _buildMenuItem(
                    icon: Icons.location_on_outlined,
                    title: context.tr('addresses'),
                    subtitle: user.address,
                    onTap: () => _showAddressDialog(user),
                  ),
                  _buildMenuItem(
                    icon: Icons.person_outline_rounded,
                    title: context.tr('edit_profile'),
                    subtitle: context.tr('edit_profile_sub'),
                    onTap: () => _showEditProfileDialog(user),
                  ),
                  _buildMenuItem(
                    icon: Icons.headset_mic_outlined,
                    title: context.tr('help_support'),
                    subtitle: context.tr('help_sub'),
                    onTap: _showHelpSupportDialog,
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: AppTheme.borderLight),
                  ),

                  // Clean Sign Out Row (matching AllBlink)
                  ListTile(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          title: const Text('Sign Out?', style: TextStyle(fontWeight: FontWeight.w800)),
                          content: const Text('Are you sure you want to sign out of your account?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                context.read<CartProvider>().logout();
                              },
                              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.discountCoral),
                              child: const Text('Sign Out', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      );
                    },
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    leading: const Icon(Icons.logout_rounded, size: 22, color: AppTheme.discountCoral),
                    title: Text(
                      context.tr('sign_out'),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppTheme.discountCoral),
                    ),
                  ),
                ],
              ),
            ),

            // Subtle AllBlink-style Brand Footer
            Padding(
              padding: const EdgeInsets.only(bottom: 16, top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.shopping_cart_rounded, size: 20, color: AppTheme.strongSaffron),
                  const SizedBox(width: 6),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: -0.3),
                      children: [
                        TextSpan(text: 'DMR ', style: TextStyle(color: AppTheme.textPrimary)),
                        TextSpan(text: "Kirana's", style: TextStyle(color: AppTheme.strongSaffron)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailingBadge,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      leading: Icon(icon, color: AppTheme.textPrimary, size: 22),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: AppTheme.textPrimary)),
      subtitle: subtitle != null && subtitle.isNotEmpty
          ? Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary))
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingBadge != null) ...[
            trailingBadge,
            const SizedBox(width: 6),
          ],
          const Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.textSecondary),
        ],
      ),
    );
  }
}
