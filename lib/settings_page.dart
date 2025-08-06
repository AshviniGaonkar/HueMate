import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'dart:io';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final user = FirebaseAuth.instance.currentUser;
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  File? _profileImage;
  bool isDark = false;

  Future<void> _pickProfileImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });

      try {
        await user?.updatePhotoURL(pickedFile.path);
        _showMessage("Profile photo updated locally");
      } catch (e) {
        _showMessage("Failed to update profile photo: \$e");
      }
    }
  }

  Future<void> _updatePassword() async {
    try {
      await user?.updatePassword(_passwordController.text.trim());
      _showMessage("Password updated successfully");
    } catch (e) {
      _showMessage("Failed to update password: \$e");
    }
  }

  Future<void> _updateDisplayName() async {
    try {
      await user?.updateDisplayName(_displayNameController.text.trim());
      _showMessage("Display name updated successfully");
    } catch (e) {
      _showMessage("Failed to update name: \$e");
    }
  }

  Future<void> _deleteAccount() async {
    try {
      await user?.delete();
      _showMessage("Account deleted successfully");
      Navigator.of(context).pop();
    } catch (e) {
      _showMessage("Failed to delete account: \$e");
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: isDark ? ThemeData.dark() : ThemeData.light(),
      home: Scaffold(
        appBar: AppBar(
          title: const Text("Edit Profile Settings"),
          backgroundColor: Colors.deepPurple,
          actions: [
            Switch(
              value: isDark,
              onChanged: (val) {
                setState(() {
                  isDark = val;
                });
              },
            )
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: ListView(
            children: [
              Center(
                child: GestureDetector(
                  onTap: _pickProfileImage,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundImage: _profileImage != null
                        ? FileImage(_profileImage!)
                        : const AssetImage('assets/images/user1.jpg')
                    as ImageProvider,
                    child: const Align(
                      alignment: Alignment.bottomRight,
                      child: Icon(Icons.edit, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _displayNameController,
                decoration: const InputDecoration(
                  labelText: "New Display Name",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _updateDisplayName,
                child: const Text("Update Name"),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: "New Password",
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _updatePassword,
                child: const Text("Update Password"),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _deleteAccount,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                child: const Text("Delete Account"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
