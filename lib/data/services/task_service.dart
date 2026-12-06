import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/task_model.dart';
import 'database_service.dart';

class TaskService {
  final DatabaseService _dbService = DatabaseService();
  static const Duration _firebaseTimeout = Duration(seconds: 4);
  static const String _webTasksPrefix = 'taskflow_web_tasks_';

  bool get isFirebaseAvailable => Firebase.apps.isNotEmpty;

  CollectionReference _userTasksRef(String userId) {
    return FirebaseFirestore.instance.collection('users').doc(userId).collection('tasks');
  }

  // Fetch all tasks for a specific user (offline-first from SQLite)
  Future<List<TaskModel>> getTasksByUser(String userId) async {
    if (!kIsWeb) {
      final db = await _dbService.database;
      final results = await db.query(
        'tasks',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'createdAt DESC',
      );
      final localTasks = results.map((map) => TaskModel.fromMap(map)).toList();

      // If local SQLite has no tasks yet and Firebase is available, try a quick bounded fetch
      if (localTasks.isEmpty && isFirebaseAvailable) {
        try {
          final snapshot = await _userTasksRef(userId)
              .orderBy('createdAt', descending: true)
              .get()
              .timeout(_firebaseTimeout);
          final remoteTasks = snapshot.docs
              .map((doc) => TaskModel.fromMap(doc.data() as Map<String, dynamic>))
              .toList();
          for (final task in remoteTasks) {
            await db.insert(
              'tasks',
              task.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          return remoteTasks;
        } catch (e) {
          debugPrint('Firestore initial sync skipped: $e');
        }
      }

      return localTasks;
    }

    // Web platform: try Cloud Firestore, fall back to local SharedPreferences if Firestore fails
    if (isFirebaseAvailable) {
      try {
        final snapshot = await _userTasksRef(userId)
            .orderBy('createdAt', descending: true)
            .get()
            .timeout(_firebaseTimeout);
        final remoteTasks = snapshot.docs
            .map((doc) => TaskModel.fromMap(doc.data() as Map<String, dynamic>))
            .toList();
        await _saveWebTasks(userId, remoteTasks);
        return remoteTasks;
      } catch (e) {
        debugPrint('Firestore fetch error, using local web cache: $e');
      }
    }

    return _getWebTasks(userId);
  }

  Future<List<TaskModel>> _getWebTasks(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_webTasksPrefix$userId');
    if (raw == null) return [];
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    final tasks = decoded
        .map((e) => TaskModel.fromMap(e as Map<String, dynamic>))
        .toList();
    tasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return tasks;
  }

  Future<void> _saveWebTasks(String userId, List<TaskModel> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_webTasksPrefix$userId',
      jsonEncode(tasks.map((t) => t.toMap()).toList()),
    );
  }

  // Add a new task (writes to SQLite immediately; syncs to Firestore without blocking)
  Future<void> addTask(TaskModel task) async {
    if (!kIsWeb) {
      final db = await _dbService.database;
      await db.insert(
        'tasks',
        task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      final tasks = await _getWebTasks(task.userId);
      tasks.removeWhere((t) => t.id == task.id);
      tasks.insert(0, task);
      await _saveWebTasks(task.userId, tasks);
    }

    if (isFirebaseAvailable) {
      unawaited(
        _userTasksRef(task.userId)
            .doc(task.id)
            .set(task.toMap())
            .timeout(_firebaseTimeout)
            .catchError((e) {
          debugPrint('Background Firestore addTask skipped: $e');
        }),
      );
    }
  }

  // Update existing task (writes to SQLite immediately; syncs to Firestore without blocking)
  Future<void> updateTask(TaskModel task) async {
    if (!kIsWeb) {
      final db = await _dbService.database;
      await db.update(
        'tasks',
        task.toMap(),
        where: 'id = ? AND userId = ?',
        whereArgs: [task.id, task.userId],
      );
    } else {
      final tasks = await _getWebTasks(task.userId);
      final idx = tasks.indexWhere((t) => t.id == task.id);
      if (idx != -1) {
        tasks[idx] = task;
      } else {
        tasks.insert(0, task);
      }
      await _saveWebTasks(task.userId, tasks);
    }

    if (isFirebaseAvailable) {
      unawaited(
        _userTasksRef(task.userId)
            .doc(task.id)
            .set(task.toMap(), SetOptions(merge: true))
            .timeout(_firebaseTimeout)
            .catchError((e) {
          debugPrint('Background Firestore updateTask skipped: $e');
        }),
      );
    }
  }

  // Toggle completion status (writes to SQLite immediately; syncs to Firestore without blocking)
  Future<void> toggleTaskStatus(String taskId, bool isCompleted, String userId) async {
    final updatedAt = DateTime.now().toIso8601String();

    if (!kIsWeb) {
      final db = await _dbService.database;
      await db.update(
        'tasks',
        {
          'isCompleted': isCompleted ? 1 : 0,
          'updatedAt': updatedAt,
        },
        where: 'id = ? AND userId = ?',
        whereArgs: [taskId, userId],
      );
    } else {
      final tasks = await _getWebTasks(userId);
      final idx = tasks.indexWhere((t) => t.id == taskId);
      if (idx != -1) {
        tasks[idx] = tasks[idx].copyWith(
          isCompleted: isCompleted,
          updatedAt: DateTime.parse(updatedAt),
        );
        await _saveWebTasks(userId, tasks);
      }
    }

    if (isFirebaseAvailable) {
      unawaited(
        _userTasksRef(userId)
            .doc(taskId)
            .update({
              'isCompleted': isCompleted ? 1 : 0,
              'updatedAt': updatedAt,
            })
            .timeout(_firebaseTimeout)
            .catchError((e) {
          debugPrint('Background Firestore toggleTaskStatus skipped: $e');
        }),
      );
    }
  }

  // Delete task (deletes from SQLite immediately; syncs to Firestore without blocking)
  Future<void> deleteTask(String taskId, String userId) async {
    if (!kIsWeb) {
      final db = await _dbService.database;
      await db.delete(
        'tasks',
        where: 'id = ? AND userId = ?',
        whereArgs: [taskId, userId],
      );
    } else {
      final tasks = await _getWebTasks(userId);
      tasks.removeWhere((t) => t.id == taskId);
      await _saveWebTasks(userId, tasks);
    }

    if (isFirebaseAvailable) {
      unawaited(
        _userTasksRef(userId)
            .doc(taskId)
            .delete()
            .timeout(_firebaseTimeout)
            .catchError((e) {
          debugPrint('Background Firestore deleteTask skipped: $e');
        }),
      );
    }
  }
}
