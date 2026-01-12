import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _usersCollection = 'users';
  static const String _prefUserId = 'current_user_id';
  static const String _prefUserEmail = 'current_user_email';

  // Hash password using SHA-256
  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Save user session
  Future<void> _saveUserSession(String userId, String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserId, userId);
    await prefs.setString(_prefUserEmail, email);
  }

  // Clear user session
  Future<void> _clearUserSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserId);
    await prefs.remove(_prefUserEmail);
  }

  // Get current user ID from session
  Future<String?> getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefUserId);
  }

  // Get current user email from session
  Future<String?> getCurrentUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefUserEmail);
  }

  // Check if user is logged in
  Future<bool> isUserLoggedIn() async {
    final userId = await getCurrentUserId();
    return userId != null;
  }

  // Register new user with Firebase Auth
  Future<Map<String, dynamic>> registerUser({
    required String fullName,
    required String email,
    required String password,
    String role = 'student',
    int status = 1,
  }) async {
    try {
      // Check if email already exists in Firebase Auth
      final signInMethods = await _auth.fetchSignInMethodsForEmail(email);
      if (signInMethods.isNotEmpty) {
        return {
          'success': false,
          'message': 'Email already registered'
        };
      }

      // Create user in Firebase Authentication
      final UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.toLowerCase(),
        password: password,
      );

      final User? user = userCredential.user;
      if (user == null) {
        return {
          'success': false,
          'message': 'Failed to create user account'
        };
      }

      // Hash password for storage in Firestore (optional - for backward compatibility)
      final hashedPassword = _hashPassword(password);

      // Create user document in Firestore
      final userData = {
        'id': user.uid,
        'full_name': fullName,
        'email': email.toLowerCase(),
        'password': hashedPassword, // Store hashed password for backward compatibility
        'role': role,
        'status': status,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };

      await _firestore
          .collection(_usersCollection)
          .doc(user.uid)
          .set(userData);

      // Save session
      await _saveUserSession(user.uid, email.toLowerCase());

      return {
        'success': true,
        'message': 'Registration successful',
        'userId': user.uid,
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'message': 'Registration failed: ${e.message}'
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Registration failed: ${e.toString()}'
      };
    }
  }

  // Login user with Firebase Auth
  Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      // Sign in with Firebase Auth
      final UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email.toLowerCase(),
        password: password,
      );

      final User? user = userCredential.user;
      if (user == null) {
        return {
          'success': false,
          'message': 'Login failed'
        };
      }

      // Get user data from Firestore
      final userDoc = await _firestore
          .collection(_usersCollection)
          .doc(user.uid)
          .get();

      if (!userDoc.exists) {
        await _auth.signOut();
        return {
          'success': false,
          'message': 'User profile not found'
        };
      }

      final userData = userDoc.data()!;

      // Check if user is active
      if (userData['status'] != 1) {
        await _auth.signOut();
        return {
          'success': false,
          'message': 'Account is deactivated'
        };
      }

      // Save session
      await _saveUserSession(user.uid, email.toLowerCase());

      return {
        'success': true,
        'message': 'Login successful',
        'userId': user.uid,
        'userData': userData,
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'message': 'Login failed: ${e.message}'
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Login failed: ${e.toString()}'
      };
    }
  }

  // Logout user
  Future<void> logout() async {
    await _auth.signOut();
    await _clearUserSession();
  }

  // Get current user profile
  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final userId = await getCurrentUserId();
    if (userId == null) return null;

    final userDoc = await _firestore
        .collection(_usersCollection)
        .doc(userId)
        .get();

    if (!userDoc.exists) {
      await _clearUserSession();
      return null;
    }

    return userDoc.data();
  }

  // Update user profile
  Future<Map<String, dynamic>> updateUserProfile({
    required String fullName,
    required String email,
    String? currentPassword,
    String? newPassword,
  }) async {
    try {
      final userId = await getCurrentUserId();
      if (userId == null) {
        return {
          'success': false,
          'message': 'User not logged in'
        };
      }

      final userDoc = await _firestore
          .collection(_usersCollection)
          .doc(userId)
          .get();

      if (!userDoc.exists) {
        return {
          'success': false,
          'message': 'User not found'
        };
      }

      final userData = userDoc.data()!;
      final updateData = {
        'full_name': fullName,
        'updated_at': FieldValue.serverTimestamp(),
      };

      // Check if email is being changed
      if (email.toLowerCase() != userData['email']) {
        // Verify if new email already exists
        final existingUser = await _firestore
            .collection(_usersCollection)
            .where('email', isEqualTo: email.toLowerCase())
            .get();

        if (existingUser.docs.isNotEmpty) {
          return {
            'success': false,
            'message': 'Email already exists'
          };
        }
        updateData['email'] = email.toLowerCase();
      }

      // Check if password is being changed
      if (newPassword != null && newPassword.isNotEmpty) {
        if (currentPassword == null || currentPassword.isEmpty) {
          return {
            'success': false,
            'message': 'Current password is required to set new password'
          };
        }

        // Verify current password and update in Firebase Auth
        final user = _auth.currentUser;
        if (user != null) {
          final credential = EmailAuthProvider.credential(
            email: userData['email'],
            password: currentPassword,
          );
          
          try {
            await user.reauthenticateWithCredential(credential);
            await user.updatePassword(newPassword);
          } on FirebaseAuthException catch (e) {
            return {
              'success': false,
              'message': 'Current password is incorrect: ${e.message}'
            };
          }
        }

        // Update password in Firestore for backward compatibility
        updateData['password'] = _hashPassword(newPassword);
      }

      await _firestore
          .collection(_usersCollection)
          .doc(userId)
          .update(updateData);

      // Update session if email changed
      if (email.toLowerCase() != userData['email']) {
        await _saveUserSession(userId, email.toLowerCase());
      }

      return {
        'success': true,
        'message': 'Profile updated successfully'
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Update failed: ${e.toString()}'
      };
    }
  }

  // Create user by admin (without password - user will reset password)
// Create user by admin with specified password
Future<Map<String, dynamic>> createUserByAdmin({
  required String fullName,
  required String email,
  required String password,
  required String role,
  int status = 1,
}) async {
  try {
    // Check if email already exists in Firebase Auth
    final signInMethods = await _auth.fetchSignInMethodsForEmail(email);
    if (signInMethods.isNotEmpty) {
      return {
        'success': false,
        'message': 'Email already registered'
      };
    }

    // Validate password length
    if (password.length < 6) {
      return {
        'success': false,
        'message': 'Password must be at least 6 characters long'
      };
    }

    // Create user in Firebase Authentication
    final UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
      email: email.toLowerCase(),
      password: password,
    );

    final User? user = userCredential.user;
    if (user == null) {
      return {
        'success': false,
        'message': 'Failed to create user account'
      };
    }

    // Hash password for storage in Firestore (for backward compatibility)
    final hashedPassword = _hashPassword(password);

    // Create user document in Firestore
    final userData = {
      'id': user.uid,
      'full_name': fullName,
      'email': email.toLowerCase(),
      'password': hashedPassword,
      'role': role,
      'status': status,
      'created_by_admin': true,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };

    await _firestore
        .collection(_usersCollection)
        .doc(user.uid)
        .set(userData);

    return {
      'success': true,
      'message': 'User created successfully',
      'userId': user.uid,
    };
  } on FirebaseAuthException catch (e) {
    String errorMessage = 'User creation failed';
    
    switch (e.code) {
      case 'email-already-in-use':
        errorMessage = 'Email address is already in use';
        break;
      case 'invalid-email':
        errorMessage = 'Email address is invalid';
        break;
      case 'operation-not-allowed':
        errorMessage = 'Email/password accounts are not enabled';
        break;
      case 'weak-password':
        errorMessage = 'Password is too weak';
        break;
      default:
        errorMessage = 'User creation failed: ${e.message}';
    }
    
    return {
      'success': false,
      'message': errorMessage
    };
  } catch (e) {
    return {
      'success': false,
      'message': 'User creation failed: ${e.toString()}'
    };
  }
}

  // Generate temporary password
  String _generateTemporaryPassword() {
    final random = DateTime.now().millisecondsSinceEpoch.toString();
    return 'Temp${random.substring(random.length - 6)}!';
  }

  // Forgot password
  Future<Map<String, dynamic>> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.toLowerCase());
      return {
        'success': true,
        'message': 'Password reset instructions sent to your email'
      };
    } on FirebaseAuthException catch (e) {
      return {
        'success': false,
        'message': 'Password reset failed: ${e.message}'
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Password reset failed: ${e.toString()}'
      };
    }
  }

  // Get current Firebase User
  User? getCurrentFirebaseUser() {
    return _auth.currentUser;
  }
}