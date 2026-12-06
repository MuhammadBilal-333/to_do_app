import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../app/constants/app_colors.dart';
import '../../../data/models/task_model.dart';
import '../../../data/services/task_service.dart';
import '../../auth/controllers/auth_controller.dart';

enum TaskFilter { all, pending, completed }

enum TaskSort {
  dueDateAsc('Due Date (Earliest)'),
  dueDateDesc('Due Date (Latest)'),
  priorityDesc('Priority (High to Low)'),
  priorityAsc('Priority (Low to High)');

  final String label;
  const TaskSort(this.label);
}

class HomeController extends GetxController {
  final TaskService _taskService = TaskService();
  final AuthController _authController = Get.find<AuthController>();

  // State
  final RxList<TaskModel> tasks = <TaskModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxString searchQuery = ''.obs;
  final Rx<TaskFilter> selectedFilter = TaskFilter.all.obs;
  final Rx<TaskSort> selectedSort = TaskSort.dueDateAsc.obs;

  // Search controller
  final TextEditingController searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    loadTasks();
  }



  // Statistics
  int get totalCount => tasks.length;
  int get completedCount => tasks.where((t) => t.isCompleted).length;
  int get pendingCount => tasks.where((t) => !t.isCompleted).length;

  // Filtered & Sorted task list
  List<TaskModel> get filteredTasks {
    List<TaskModel> list = List.from(tasks);

    // 1. Filter by status
    if (selectedFilter.value == TaskFilter.pending) {
      list = list.where((t) => !t.isCompleted).toList();
    } else if (selectedFilter.value == TaskFilter.completed) {
      list = list.where((t) => t.isCompleted).toList();
    }

    // 2. Search by title
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(query) ||
              t.description.toLowerCase().contains(query))
          .toList();
    }

    // 3. Sorting
    list.sort((a, b) {
      switch (selectedSort.value) {
        case TaskSort.dueDateAsc:
          return a.dueDate.compareTo(b.dueDate);
        case TaskSort.dueDateDesc:
          return b.dueDate.compareTo(a.dueDate);
        case TaskSort.priorityDesc:
          return _priorityWeight(b.priority).compareTo(_priorityWeight(a.priority));
        case TaskSort.priorityAsc:
          return _priorityWeight(a.priority).compareTo(_priorityWeight(b.priority));
      }
    });

    return list;
  }

  int _priorityWeight(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return 3;
      case TaskPriority.medium:
        return 2;
      case TaskPriority.low:
        return 1;
    }
  }

  // Load tasks for logged in user
  Future<void> loadTasks() async {
    final user = _authController.currentUser.value;
    if (user == null) return;

    try {
      isLoading.value = true;
      final fetched = await _taskService.getTasksByUser(user.id);
      tasks.assignAll(fetched);
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to load tasks: $e',
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Toggle completion
  Future<void> toggleTaskStatus(TaskModel task) async {
    final user = _authController.currentUser.value;
    if (user == null) return;

    final newStatus = !task.isCompleted;
    try {
      // Optimistic UI update
      final index = tasks.indexWhere((t) => t.id == task.id);
      if (index != -1) {
        tasks[index] = task.copyWith(isCompleted: newStatus);
      }

      await _taskService.toggleTaskStatus(task.id, newStatus, user.id);
    } catch (e) {
      // Revert on error
      await loadTasks();
      Get.snackbar(
        'Error',
        'Failed to update task status: $e',
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  // Delete task
  Future<void> deleteTask(TaskModel task) async {
    final user = _authController.currentUser.value;
    if (user == null) return;

    try {
      await _taskService.deleteTask(task.id, user.id);
      tasks.removeWhere((t) => t.id == task.id);

      Get.snackbar(
        'Task Deleted',
        '"${task.title}" has been deleted',
        backgroundColor: AppColors.info.withValues(alpha: 0.9),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to delete task: $e',
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  void setFilter(TaskFilter filter) {
    selectedFilter.value = filter;
  }

  void setSort(TaskSort sort) {
    selectedSort.value = sort;
  }

  void setSearchQuery(String q) {
    searchQuery.value = q;
  }

  void clearSearch() {
    searchController.clear();
    searchQuery.value = '';
  }
}
