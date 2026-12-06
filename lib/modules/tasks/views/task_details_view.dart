import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../app/constants/app_colors.dart';
import '../../../app/constants/app_icons.dart';
import '../../../app/constants/app_strings.dart';
import '../../../app/routes/app_routes.dart';
import '../../../data/models/task_model.dart';
import '../../../shared/widgets/confirmation_dialog.dart';
import '../../../shared/widgets/custom_button.dart';
import '../controllers/task_controller.dart';

class TaskDetailsView extends GetView<TaskController> {
  const TaskDetailsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(AppIcons.back, color: AppColors.textPrimary, size: 20),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          AppStrings.taskDetails,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Task',
            icon: const Icon(AppIcons.edit, color: AppColors.primary),
            onPressed: () {
              final task = controller.currentTask.value;
              if (task != null) {
                controller.loadTaskForEditing(task);
                Get.toNamed(AppRoutes.editTask, arguments: task);
              }
            },
          ),
          IconButton(
            tooltip: 'Delete Task',
            icon: const Icon(AppIcons.delete, color: AppColors.error),
            onPressed: () {
              ConfirmationDialog.show(
                context,
                title: AppStrings.deleteTaskTitle,
                message: AppStrings.deleteTaskMessage,
                confirmText: AppStrings.deleteTask,
                confirmColor: AppColors.error,
                onConfirm: () => controller.deleteTask(),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          final task = controller.currentTask.value;
          if (task == null) {
            return const Center(child: Text('No task details available'));
          }

          final dateFormat = DateFormat('EEEE, MMMM dd, yyyy');
          final formattedDueDate = dateFormat.format(task.dueDate);
          final formattedCreated = DateFormat('MMM dd, yyyy hh:mm a').format(task.createdAt);

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Status & Priority Badges
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: task.isCompleted
                            ? AppColors.priorityLowBg
                            : AppColors.priorityMediumBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            task.isCompleted ? AppIcons.completed : AppIcons.pending,
                            size: 16,
                            color: task.isCompleted
                                ? AppColors.completed
                                : AppColors.pending,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            task.isCompleted ? 'Completed' : 'Pending',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: task.isCompleted
                                  ? AppColors.completed
                                  : AppColors.pending,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Priority Badge
                    _buildPriorityBadge(task.priority),
                  ],
                ),
                const SizedBox(height: 20),

                // Card with Details
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Task Title
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: AppColors.cardBorder, height: 1),
                      const SizedBox(height: 16),

                      // Description
                      const Text(
                        'Description',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        task.description.trim().isNotEmpty
                            ? task.description
                            : 'No description provided.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: task.description.trim().isNotEmpty
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Metadata Info List
                      _buildInfoRow(
                        AppIcons.calendar,
                        'Due Date',
                        formattedDueDate,
                        AppColors.primary,
                      ),
                      const SizedBox(height: 14),
                      _buildInfoRow(
                        AppIcons.clock,
                        'Created On',
                        formattedCreated,
                        AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Status Toggle Button
                CustomButton(
                  text: task.isCompleted ? 'Mark as Pending' : 'Mark as Completed',
                  icon: task.isCompleted ? AppIcons.pending : AppIcons.check,
                  backgroundColor: task.isCompleted ? AppColors.pending : AppColors.completed,
                  onPressed: () => controller.toggleCurrentTaskStatus(),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildPriorityBadge(TaskPriority priority) {
    Color color;
    Color bgColor;

    switch (priority) {
      case TaskPriority.high:
        color = AppColors.priorityHigh;
        bgColor = AppColors.priorityHighBg;
        break;
      case TaskPriority.medium:
        color = AppColors.priorityMedium;
        bgColor = AppColors.priorityMediumBg;
        break;
      case TaskPriority.low:
        color = AppColors.priorityLow;
        bgColor = AppColors.priorityLowBg;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.flag, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            '${priority.displayName} Priority',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color iconColor) {
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
