import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../app/constants/app_colors.dart';
import '../../../app/constants/app_icons.dart';
import '../../../app/constants/app_strings.dart';
import '../../../app/routes/app_routes.dart';
import '../../../shared/widgets/confirmation_dialog.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/task_card.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../tasks/controllers/task_controller.dart';
import '../controllers/home_controller.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: Obx(() {
          final user = authController.currentUser.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, ${user?.name.split(' ').first ?? 'User'} 👋',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                AppStrings.appTagline,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          );
        }),
        actions: [
          IconButton(
            tooltip: AppStrings.logout,
            icon: const Icon(AppIcons.logout, color: AppColors.textSecondary),
            onPressed: () {
              ConfirmationDialog.show(
                context,
                title: AppStrings.logoutConfirmTitle,
                message: AppStrings.logoutConfirmMessage,
                confirmText: AppStrings.logout,
                confirmColor: AppColors.error,
                onConfirm: () => authController.logout(),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        elevation: 4,
        highlightElevation: 8,
        onPressed: () {
          if (Get.isRegistered<TaskController>()) {
            Get.find<TaskController>().resetForm();
          }
          Get.toNamed(AppRoutes.addTask);
        },
        icon: const Icon(AppIcons.add, color: Colors.white),
        label: const Text(
          'New Task',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: controller.loadTasks,
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Statistics Cards Row
              _buildStatsSection(),
              const SizedBox(height: 20),

              // 2. Search Field
              _buildSearchBar(),
              const SizedBox(height: 16),

              // 3. Filter Chips and Sort Button
              _buildFilterAndSortRow(context),
              const SizedBox(height: 16),

              // 4. Task List View / Empty State
              _buildTaskListSection(),
              const SizedBox(height: 80), // extra padding for FAB
            ],
          ),
        ),
      ),
    );
  }

  // --- Statistics Cards ---
  Widget _buildStatsSection() {
    return Obx(() {
      return Row(
        children: [
          Expanded(
            child: _buildStatCard(
              title: AppStrings.totalTasks,
              count: controller.totalCount,
              accentColor: AppColors.primary,
              icon: AppIcons.task,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStatCard(
              title: AppStrings.pendingTasks,
              count: controller.pendingCount,
              accentColor: AppColors.pending,
              icon: AppIcons.inProgress,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStatCard(
              title: AppStrings.completedTasks,
              count: controller.completedCount,
              accentColor: AppColors.completed,
              icon: AppIcons.completed,
            ),
          ),
        ],
      );
    });
  }

  Widget _buildStatCard({
    required String title,
    required int count,
    required Color accentColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              Icon(icon, size: 16, color: accentColor),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: accentColor,
            ),
          ),
        ],
      ),
    );
  }

  // --- Search Bar ---
  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
      ),
      child: TextField(
        controller: controller.searchController,
        onChanged: controller.setSearchQuery,
        style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: AppStrings.searchHint,
          hintStyle: const TextStyle(fontSize: 14, color: AppColors.textMuted),
          prefixIcon: const Icon(AppIcons.search, color: AppColors.textSecondary, size: 20),
          suffixIcon: Obx(() {
            if (controller.searchQuery.value.isNotEmpty) {
              return IconButton(
                icon: const Icon(AppIcons.close, size: 18, color: AppColors.textSecondary),
                onPressed: controller.clearSearch,
              );
            }
            return const SizedBox.shrink();
          }),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  // --- Filter Chips & Sort Dropdown ---
  Widget _buildFilterAndSortRow(BuildContext context) {
    return Row(
      children: [
        // Filter Chips
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Obx(() {
              return Row(
                children: [
                  _buildFilterChip('All', TaskFilter.all),
                  const SizedBox(width: 8),
                  _buildFilterChip('Pending', TaskFilter.pending),
                  const SizedBox(width: 8),
                  _buildFilterChip('Completed', TaskFilter.completed),
                ],
              );
            }),
          ),
        ),

        // Sort Button
        PopupMenuButton<TaskSort>(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder, width: 1.2),
            ),
            child: const Icon(AppIcons.sort, size: 18, color: AppColors.textSecondary),
          ),
          tooltip: 'Sort Tasks',
          onSelected: controller.setSort,
          itemBuilder: (context) => TaskSort.values.map((sort) {
            final isSelected = controller.selectedSort.value == sort;
            return PopupMenuItem<TaskSort>(
              value: sort,
              child: Row(
                children: [
                  if (isSelected)
                    const Icon(Icons.check, size: 16, color: AppColors.primary)
                  else
                    const SizedBox(width: 16),
                  const SizedBox(width: 8),
                  Text(
                    sort.label,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? AppColors.primary : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, TaskFilter filter) {
    final isSelected = controller.selectedFilter.value == filter;
    return GestureDetector(
      onTap: () => controller.setFilter(filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.cardBorder,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  // --- Task List Section ---
  Widget _buildTaskListSection() {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: LoadingWidget(message: 'Loading tasks...'),
        );
      }

      final taskList = controller.filteredTasks;

      if (taskList.isEmpty) {
        return _buildEmptyState();
      }

      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: taskList.length,
        itemBuilder: (context, index) {
          final task = taskList[index];
          return TaskCard(
            task: task,
            onTap: () => Get.toNamed(AppRoutes.taskDetails, arguments: task),
            onStatusChanged: (_) => controller.toggleTaskStatus(task),
            onEdit: () {
              if (Get.isRegistered<TaskController>()) {
                Get.find<TaskController>().loadTaskForEditing(task);
              }
              Get.toNamed(AppRoutes.editTask, arguments: task);
            },
            onDelete: () {
              ConfirmationDialog.show(
                context,
                title: AppStrings.deleteTaskTitle,
                message: AppStrings.deleteTaskMessage,
                confirmText: AppStrings.deleteTask,
                confirmColor: AppColors.error,
                onConfirm: () => controller.deleteTask(task),
              );
            },
          );
        },
      );
    });
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 24),
        child: Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                AppIcons.task,
                size: 40,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              AppStrings.noTasksFound,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              AppStrings.noTasksSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
