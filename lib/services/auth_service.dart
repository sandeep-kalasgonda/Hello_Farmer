import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/constants/app_constants.dart';
import 'package:rxdart/rxdart.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Create user object based on FirebaseUser
  CustomUser? _userFromFirebaseUser(User? user) {
    return user != null ? CustomUser(uid: user.uid) : null;
  }

  // Auth change user stream with Firestore data
  Stream<CustomUser?> get user {
    return _auth.authStateChanges().switchMap((User? firebaseUser) {
      if (firebaseUser == null) {
        return Stream.value(null);
      }

      return FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .doc(firebaseUser.uid)
          .snapshots()
          .map((doc) {
        if (doc.exists && doc.data() != null) {
          return CustomUser.fromMap(doc.data()!, firebaseUser.uid);
        }
        return CustomUser(uid: firebaseUser.uid);
      });
    });
  }

  // Sign in with email and password
  Future<CustomUser?> signInWithEmailAndPassword(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      User? user = result.user;
      return _userFromFirebaseUser(user);
    } catch (e) {
      return null;
    }
  }

  // Register with email and password
  Future<CustomUser?> registerWithEmailAndPassword(
      String email, String password, String mobileNumber) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
      User? user = result.user;

      if (user != null) {
        await FirebaseFirestore.instance
            .collection(AppConstants.usersCollection)
            .doc(user.uid)
            .set({
          AppConstants.userEmailField: email,
          AppConstants.userPhoneField: mobileNumber,
          'roleSelected': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      return _userFromFirebaseUser(user);
    } catch (e) {
      return null;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      return await _auth.signOut();
    } catch (e) {
      return;
    }
  }

  // Sign in with Google
  Future<CustomUser?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      UserCredential result = await _auth.signInWithCredential(credential);
      User? user = result.user;

      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection(AppConstants.usersCollection)
            .doc(user.uid)
            .get();

        if (!userDoc.exists) {
          await FirebaseFirestore.instance
              .collection(AppConstants.usersCollection)
              .doc(user.uid)
              .set({
            AppConstants.userEmailField: user.email,
            'name': user.displayName,
            AppConstants.userPhoneField: user.phoneNumber,
            'roleSelected': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }

      return _userFromFirebaseUser(user);
    } catch (e) {
      return null;
    }
  }

  // Send OTP to phone
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required Function(String) onError,
    required Function(PhoneAuthCredential) onAutoVerify,
    int? resendToken,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      forceResendingToken: resendToken,
      verificationCompleted: (PhoneAuthCredential credential) async {
        onAutoVerify(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        onError(e.message ?? 'Verification failed');
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId, resendToken);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  // Verify OTP and sign in
  Future<CustomUser?> signInWithOTP(String verificationId, String smsCode, {String? name}) {
    final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: smsCode);
    return signInWithPhoneCredential(credential, name: name);
  }

  /// Used for both typed OTPs and Android's automatic SMS verification.
  Future<CustomUser?> signInWithPhoneCredential(PhoneAuthCredential credential, {String? name}) async {
    try {
      UserCredential result = await _auth.signInWithCredential(credential);
      User? user = result.user;

      if (user != null) {
        final userRef = FirebaseFirestore.instance.collection(AppConstants.usersCollection).doc(user.uid);
        final userDoc = await userRef.get();
        final trimmedName = name?.trim() ?? '';

        if (!userDoc.exists) {
          await userRef.set({
            AppConstants.userPhoneField: user.phoneNumber,
            if (trimmedName.isNotEmpty) AppConstants.userNameField: trimmedName,
            'roleSelected': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } else if (trimmedName.isNotEmpty) {
          await userRef.update({AppConstants.userNameField: trimmedName});
        }
      }

      return _userFromFirebaseUser(user);
    } catch (e) {
      return null;
    }
  }
}
