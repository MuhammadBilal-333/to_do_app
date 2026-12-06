import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../app/constants/app_colors.dart';
import '../../../data/models/task_model.dart';
import '../../../data/services/task_service.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../home/controllers/home_controller.dart';

class TaskController extends GetxController {
  final TaskService _taskService = TaskService();

  // Form State
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  final Rx<DateTime> selectedDueDate = DateTime.now().add(const Duration(days: 1)).obs;
  final Rx<TaskPriority> selectedPriority = TaskPriority.medium.obs;
  final RxBool isEditing = false.obs;
  final RxBool isSaving = false.obs;
  final Rx<TaskModel?> currentTask = Rx<TaskModel?>(null);

  @override
  void onInit() {
    super.onInit();
    // Check if arguments were passed (for edit or details)
    if (Get.arguments is TaskModel) {
      final task = Get.arguments as TaskModel;
      loadTaskForEditing(task);
    }
  }


  void resetForm() {
    titleController.clear();
    descriptionController.clear();
    selectedDueDate.value = DateTime.now().add(const Duration(days: 1));
    selectedPriority.value = TaskPriority.medium;
    isEditing.value = false;
    currentTask.value = null;
  }

  void loadTaskForEditing(TaskModel task) {
    currentTask.value = task;
    isEditing.value = true;
    titleController.text = task.title;
    descriptionController.text = task.description;
    selectedDueDate.value = task.dueDate;
    selectedPriority.value = task.priority;
  }

  void setPriority(TaskPriority priority) {
    selectedPriority.value = priority;
  }

  void setDueDate(DateTime date) {
    selectedDueDate.value = date;
  }

  // Save or Update task
  Future<void> saveTask() async {
    if (!formKey.currentState!.validate()) return;

    final authController = Get.find<AuthController>();
    final user = authController.currentUser.value;
    if (user == null) {
      Get.snackbar(
        'Authentication Error',
        'You must be logged in to save tasks',
        backgroundColor: AppColors.error,
        colorText: Colors.white,
      );
      return;
    }

    try {
      isSaving.value = true;

      final taskTitle = titleController.text.trim();
      final bool wasEditing = isEditing.value;

      if (wasEditing && currentTask.value != null) {
        // Update task
        final updatedTask = currentTask.value!.copyWith(
          title: taskTitle,
          description: descriptionController.text.trim(),
          dueDate: selectedDueDate.value,
          priority: selectedPriority.value,
          updatedAt: DateTime.now(),
        );

        await _taskService.updateTask(updatedTask);
        currentTask.value = updatedTask;
      } else {
        // Create new task
        final newTask = TaskModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: user.id,
          title: taskTitle,
          description: descriptionController.text.trim(),
          dueDate: selectedDueDate.value,
          priority: selectedPriority.value,
          isCompleted: false,
          createdAt: DateTime.now(),
        );

        await _taskService.addTask(newTask);
      }

      // 1. Clear all text fields and reset state
      resetForm();

      // 2. Refresh home dashboard tasks
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().loadTasks();
      }

      // 3. Return to previous page smoothly
      Get.back();

      // 4. Display success feedback on Home Page
      Get.snackbar(
        wasEditing ? 'Task Updated' : 'Task Created',
        wasEditing
            ? 'Task "$taskTitle" updated successfully'
            : 'Task "$taskTitle" added to your list',
        backgroundColor: AppColors.success.withValues(alpha: 0.9),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      Get.snackbar(
        'Save Failed',
        'Could not save task: $e',
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isSaving.value = false;
    }
  }

  // Delete task from details view
  Future<void> deleteTask() async {
    final task = currentTask.value;
    if (task == null) return;

    final authController = Get.find<AuthController>();
    final user = authController.currentUser.value;
    if (user == null) return;

    try {
      await _taskService.deleteTask(task.id, user.id);
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().loadTasks();
      }
      Get.back(); // close details view
      Get.snackbar(
        'Task Deleted',
        'The task was successfully deleted',
        backgroundColor: AppColors.info.withValues(alpha: 0.9),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(16),
      );
    } catch (e) {
      Get.snackbar(
        'Delete Failed',
        'Could not delete task: $e',
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  // Toggle status from details view
  Future<void> toggleCurrentTaskStatus() async {
    final task = currentTask.value;
    if (task == null) return;

    final authController = Get.find<AuthController>();
    final user = authController.currentUser.value;
    if (user == null) return;

    final newStatus = !task.isCompleted;
    try {
      await _taskService.toggleTaskStatus(task.id, newStatus, user.id);
      currentTask.value = task.copyWith(isCompleted: newStatus);

      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().loadTasks();
      }
    } catch (e) {
      Get.snackbar(
        'Update Failed',
        'Could not update status: $e',
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  // Validation
  String? validateTitle(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Task title is required';
    }
    if (value.trim().length < 3) {
      return 'Title must be at least 3 characters long';
    }
    return null;
  }
}
