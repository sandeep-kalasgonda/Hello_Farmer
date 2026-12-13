import 'package:flutter/material.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/enums/user_role.dart';
import 'package:hello_farmer/screens/authenticate_screen.dart';
import 'package:hello_farmer/screens/home_screen.dart';
import 'package:hello_farmer/screens/owner/owner_home_screen.dart';
import 'package:hello_farmer/screens/language_selection_screen.dart';
import 'package:hello_farmer/screens/role_selection_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/widgets/notification_listener.dart' as custom;
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class Wrapper extends StatelessWidget {
  const Wrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<CustomUser?>(context);
    final lang = Provider.of<LanguageService>(context);

    if (lang.isFirstTime) {
      return const LanguageSelectionScreen();
    }

    if (user == null) {
      return AuthenticateScreen();
    }

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(user.uid).get(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load your profile.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final roleSelected = snapshot.data?.data() != null && 
            (snapshot.data!.data() as Map<String, dynamic>)['roleSelected'] == true;

        if (!roleSelected) {
          return RoleSelectionScreen(userId: user.uid, phone: user.phone);
        }

        if (user.role == UserRole.owner || user.role == UserRole.both) {
          return const custom.NotificationListener(child: OwnerHomeScreen());
        }

        return custom.NotificationListener(child: MyHomePage(title: 'Hello Farmer'));
      },
    );
  }
}
