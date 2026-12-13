import 'package:flutter/material.dart';
import 'package:hello_farmer/enums/user_role.dart';
import 'package:hello_farmer/constants/app_constants.dart';
import 'package:hello_farmer/wrapper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RoleSelectionScreen extends StatefulWidget {
  final String userId;
  final String? name;
  final String? phone;

  const RoleSelectionScreen({
    super.key,
    required this.userId,
    this.name,
    this.phone,
  });

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  UserRole? _selectedRole;
  bool _loading = false;
  String? _userName;
  String? _userPhone;
  String? _userEmail;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final doc = await FirebaseFirestore.instance
        .collection(AppConstants.usersCollection)
        .doc(widget.userId)
        .get();
    
    if (doc.exists && mounted) {
      final data = doc.data();
      setState(() {
        _userName = data?['name'] as String? ?? widget.name;
        _userPhone = data?['phone'] as String? ?? widget.phone;
        _userEmail = data?['email'] as String?;
      });
    }
  }

  Future<void> _saveRole() async {
    if (_selectedRole == null) return;

    setState(() => _loading = true);

    try {
      await FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .doc(widget.userId)
          .set({
        AppConstants.userRoleField: _selectedRole!.name,
        if (_userName != null) AppConstants.userNameField: _userName,
        if (_userPhone != null) AppConstants.userPhoneField: _userPhone,
        if (_userEmail != null) AppConstants.userEmailField: _userEmail,
        'roleSelected': true,
      }, SetOptions(merge: true));

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const Wrapper()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 64),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    const Spacer(),
                    Icon(Icons.person_outline, size: 64, color: Colors.green[700]),
                    const SizedBox(height: 24),
                    const Text('Choose Your Role', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 48),
                    _buildRoleCard(UserRole.farmer, Icons.agriculture, 'I need tractors'),
                    const SizedBox(height: 12),
                    _buildRoleCard(UserRole.owner, Icons.business, 'I own tractors'),
                    const SizedBox(height: 12),
                    _buildRoleCard(UserRole.both, Icons.swap_horiz, 'Both'),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green[700],
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _selectedRole == null || _loading ? null : _saveRole,
                        child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Continue', style: TextStyle(fontSize: 16)),
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard(UserRole role, IconData icon, String title) {
    final isSelected = _selectedRole == role;
    return InkWell(
      onTap: () => setState(() => _selectedRole = role),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: isSelected ? Colors.green[700]! : Colors.grey[300]!, width: 2),
          borderRadius: BorderRadius.circular(12),
          color: isSelected ? Colors.green[50] : null,
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.green[700] : Colors.grey[600]),
            const SizedBox(width: 16),
            Text(title, style: TextStyle(fontSize: 16, fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal)),
            const Spacer(),
            if (isSelected) Icon(Icons.check_circle, color: Colors.green[700]),
          ],
        ),
      ),
    );
  }
}
