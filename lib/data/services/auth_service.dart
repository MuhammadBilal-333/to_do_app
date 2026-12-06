import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/user_model.dart';
import 'database_service.dart';

class AuthService {
  final DatabaseService _dbService = DatabaseService();
  static const String _sessionUserKey = 'taskflow_active_user_id';
  static const String _sessionUserNameKey = 'taskflow_active_user_name';
  static const String _sessionUserEmailKey = 'taskflow_active_user_email';
  static const String _webUsersKey = 'taskflow_web_users';
  static const String _sessionSalt = 'taskflow_secure_salt_2026';
  static const Duration _firebaseTimeout = Duration(seconds: 5);

  bool get isFirebaseAvailable => Firebase.apps.isNotEmpty;

  // Secure Password Hashing - Never store plain text passwords!
  String hashPassword(String password) {
    final bytes = utf8.encode(password + _sessionSalt);
    return sha256.convert(bytes).toString();
  }

  // Register a new user (offline-first with SQLite, optional background Firebase sync)
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedName = name.trim();

    if (kIsWeb) {
      return _registerWithFirebase(
        name: trimmedName,
        email: normalizedEmail,
        password: password,
      );
    }

    final db = await _dbService.database;
    final existing = await db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [normalizedEmail],
    );

    if (existing.isNotEmpty) {
      throw Exception('An account with this email already exists.');
    }

    final userId = DateTime.now().millisecondsSinceEpoch.toString();
    final hashedPassword = hashPassword(password);
    final user = UserModel(
      id: userId,
      name: trimmedName,
      email: normalizedEmail,
      passwordHash: hashedPassword,
      createdAt: DateTime.now(),
    );

    await db.insert(
      'users',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    await _saveUserSession(user);

    // Best-effort non-blocking Firebase sync when available
    if (isFirebaseAvailable) {
      unawaited(
        _syncRegisterToFirebase(
          user: user,
          password: password,
        ),
      );
    }

    return user;
  }

  Future<UserModel> _registerWithFirebase({
    required String name,
    required String email,
    required String password,
  }) async {
    if (isFirebaseAvailable) {
      try {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password)
            .timeout(_firebaseTimeout);

        final fbUser = credential.user!;
        try {
          await fbUser.updateDisplayName(name).timeout(_firebaseTimeout);
        } catch (_) {}

        final user = UserModel(
          id: fbUser.uid,
          name: name,
          email: email,
          createdAt: DateTime.now(),
        );

        // Best-effort Firestore profile write (never fail registration if Firestore rules block)
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.id)
              .set({
                'id': user.id,
                'name': user.name,
                'email': user.email,
                'createdAt': user.createdAt.toIso8601String(),
              })
              .timeout(_firebaseTimeout);
        } catch (e) {
          debugPrint('Firestore user profile write skipped: $e');
        }

        await _saveUserSession(user);
        return user;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use' ||
            e.code == 'invalid-email' ||
            e.code == 'weak-password') {
          throw Exception(e.message ?? 'Registration failed');
        }
        debugPrint('FirebaseAuth unavailable (${e.code}), using local web store.');
      } on TimeoutException {
        debugPrint('FirebaseAuth timed out, using local web store.');
      } catch (e) {
        debugPrint('FirebaseAuth error ($e), using local web store.');
      }
    }

    return _registerWebLocal(name: name, email: email, password: password);
  }

  Future<UserModel> _registerWebLocal({
    required String name,
    required String email,
    required String password,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webUsersKey);
    final List<dynamic> usersList = raw != null ? jsonDecode(raw) as List<dynamic> : [];

    final exists = usersList.any(
      (u) => (u['email'] as String).toLowerCase() == email,
    );
    if (exists) {
      throw Exception('An account with this email already exists.');
    }

    final user = UserModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      email: email,
      passwordHash: hashPassword(password),
      createdAt: DateTime.now(),
    );
    usersList.add(user.toMap());
    await prefs.setString(_webUsersKey, jsonEncode(usersList));
    await _saveUserSession(user);
    return user;
  }

  Future<void> _syncRegisterToFirebase({
    required UserModel user,
    required String password,
  }) async {
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: user.email,
            password: password,
          )
          .timeout(_firebaseTimeout);

      final fbUser = credential.user;
      if (fbUser != null) {
        await fbUser.updateDisplayName(user.name).timeout(_firebaseTimeout);
        await FirebaseFirestore.instance
            .collection('users')
            .doc(fbUser.uid)
            .set({
              'id': fbUser.uid,
              'name': user.name,
              'email': user.email,
              'createdAt': user.createdAt.toIso8601String(),
            })
            .timeout(_firebaseTimeout);
      }
    } catch (e) {
      debugPrint('Background Firebase register sync skipped: $e');
    }
  }

  // Login existing user (offline-first with SQLite)
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (kIsWeb) {
      return _loginWithFirebase(email: normalizedEmail, password: password);
    }

    final db = await _dbService.database;
    final hashedPassword = hashPassword(password);

    final results = await db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [normalizedEmail],
    );

    if (results.isNotEmpty) {
      final userMap = results.first;
      final storedHash = userMap['passwordHash'] as String?;
      if (storedHash != null && storedHash.isNotEmpty) {
        if (storedHash != hashedPassword) {
          throw Exception('Incorrect password. Please try again.');
        }
        final user = UserModel.fromMap(userMap);
        await _saveUserSession(user);
        return user;
      }
    }

    // If not found locally (e.g. account created previously on Firebase), try Firebase with timeout
    if (isFirebaseAvailable) {
      try {
        final fbUserModel = await _loginWithFirebase(
          email: normalizedEmail,
          password: password,
        );
        // Cache user locally for future offline logins
        final cachedUser = fbUserModel.copyWith(passwordHash: hashedPassword);
        await db.insert(
          'users',
          cachedUser.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await _saveUserSession(cachedUser);
        return cachedUser;
      } catch (e) {
        if (results.isEmpty) rethrow;
      }
    }

    throw Exception('No account found with this email.');
  }

  Future<UserModel> _loginWithFirebase({
    required String email,
    required String password,
  }) async {
    if (kIsWeb) {
      final localUser = await _tryLoginWebLocal(email: email, password: password);
      if (localUser != null) return localUser;
    }

    if (!isFirebaseAvailable) {
      throw Exception('No account found with this email.');
    }

    try {
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password)
          .timeout(_firebaseTimeout);

      final fbUser = credential.user!;
      String userName = fbUser.displayName ?? '';

      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(fbUser.uid)
            .get()
            .timeout(_firebaseTimeout);
        if (doc.exists && doc.data() != null) {
          userName = (doc.data()!['name'] as String?) ?? userName;
        }
      } catch (_) {}

      if (userName.isEmpty) {
        userName = email.split('@').first;
      }

      final user = UserModel(
        id: fbUser.uid,
        name: userName,
        email: email,
        createdAt: DateTime.now(),
      );

      await _saveUserSession(user);
      return user;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Firebase sign-in failed');
    } on TimeoutException {
      throw Exception('Connection timed out. Please try again.');
    }
  }

  Future<UserModel?> _tryLoginWebLocal({
    required String email,
    required String password,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webUsersKey);
    if (raw == null) return null;

    final List<dynamic> usersList = jsonDecode(raw) as List<dynamic>;
    final match = usersList.cast<Map<String, dynamic>>().where(
      (u) => (u['email'] as String).toLowerCase() == email,
    );
    if (match.isEmpty) return null;

    final userMap = match.first;
    if (userMap['passwordHash'] != hashPassword(password)) {
      throw Exception('Incorrect password. Please try again.');
    }
    final user = UserModel.fromMap(userMap);
    await _saveUserSession(user);
    return user;
  }

  // Restore current session (instant local lookup first)
  Future<UserModel?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString(_sessionUserKey);

    if (kIsWeb && userId != null) {
      final raw = prefs.getString(_webUsersKey);
      if (raw != null) {
        final List<dynamic> usersList = jsonDecode(raw) as List<dynamic>;
        final match = usersList.cast<Map<String, dynamic>>().where(
          (u) => u['id'] == userId,
        );
        if (match.isNotEmpty) {
          return UserModel.fromMap(match.first);
        }
      }
    }

    if (!kIsWeb && userId != null) {
      final db = await _dbService.database;
      final results = await db.query(
        'users',
        where: 'id = ?',
        whereArgs: [userId],
      );

      if (results.isNotEmpty) {
        return UserModel.fromMap(results.first);
      }
    }

    // Fallback: check Firebase Auth session if available
    if (isFirebaseAvailable) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        final cachedName = prefs.getString(_sessionUserNameKey) ?? fbUser.displayName ?? '';
        final user = UserModel(
          id: fbUser.uid,
          name: cachedName.isNotEmpty ? cachedName : fbUser.email?.split('@').first ?? 'User',
          email: fbUser.email ?? '',
          createdAt: DateTime.now(),
        );
        if (!kIsWeb) {
          try {
            final db = await _dbService.database;
            await db.insert(
              'users',
              user.copyWith(passwordHash: '').toMap(),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          } catch (_) {}
        }
        await _saveUserSession(user);
        return user;
      }
    }

    if (userId != null) {
      await prefs.remove(_sessionUserKey);
    }
    return null;
  }

  // Logout user
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionUserKey);
    await prefs.remove(_sessionUserNameKey);
    await prefs.remove(_sessionUserEmailKey);

    if (isFirebaseAvailable) {
      unawaited(
        FirebaseAuth.instance.signOut().timeout(_firebaseTimeout).catchError((_) {}),
      );
    }
  }

  Future<void> _saveUserSession(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionUserKey, user.id);
    await prefs.setString(_sessionUserNameKey, user.name);
    await prefs.setString(_sessionUserEmailKey, user.email);
  }
}
