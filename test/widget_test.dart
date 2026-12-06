import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_app/data/models/task_model.dart';
import 'package:to_do_app/data/models/user_model.dart';

void main() {
  group('UserModel Tests', () {
    test('UserModel serializes and deserializes properly', () {
      final user = UserModel(
        id: 'u123',
        name: 'Jane Doe',
        email: 'jane@example.com',
        passwordHash: 'hashed_pwd',
        createdAt: DateTime(2026, 1, 1),
      );

      final map = user.toMap();
      expect(map['id'], 'u123');
      expect(map['email'], 'jane@example.com');

      final deserialized = UserModel.fromMap(map);
      expect(deserialized.id, user.id);
      expect(deserialized.name, user.name);
      expect(deserialized.email, user.email);
    });
  });

  group('TaskModel Tests', () {
    test('TaskModel serializes and deserializes properly', () {
      final task = TaskModel(
        id: 't123',
        userId: 'u123',
        title: 'Complete Flutter Lab',
        description: 'Implement GetX and MVC architecture',
        dueDate: DateTime(2026, 10, 15),
        priority: TaskPriority.high,
        isCompleted: false,
      );

      final map = task.toMap();
      expect(map['title'], 'Complete Flutter Lab');
      expect(map['priority'], 'high');
      expect(map['isCompleted'], 0);

      final deserialized = TaskModel.fromMap(map);
      expect(deserialized.id, 't123');
      expect(deserialized.userId, 'u123');
      expect(deserialized.priority, TaskPriority.high);
      expect(deserialized.isCompleted, false);
    });

    test('TaskModel copyWith toggles completion', () {
      final task = TaskModel(
        id: 't123',
        userId: 'u123',
        title: 'Test Task',
        description: '',
        dueDate: DateTime.now(),
        priority: TaskPriority.low,
      );

      final completedTask = task.copyWith(isCompleted: true);
      expect(completedTask.isCompleted, true);
      expect(completedTask.title, 'Test Task');
    });
  });
}
