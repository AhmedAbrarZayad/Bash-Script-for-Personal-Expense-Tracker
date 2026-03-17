#!/bin/bash

source ./utils/colored_msges.sh
source ./providers/database.sh

# Source all feature modules
source ./features/categories.sh
source ./features/expenses.sh
source ./features/reports.sh
source ./features/budgets.sh
source ./features/recurring.sh
source ./features/income.sh
source ./features/export.sh
source ./features/backup.sh
source ./features/help.sh

# Auto-apply recurring expenses for premium users
if [[ "$CURRENT_USER_TYPE" == "premium" ]]; then
    apply_recurring_expenses
fi

while true; do
    clear
    gum style --border rounded --padding "1 2" \
        "Expense Tracker — $CURRENT_FIRST_NAME (${CURRENT_USER_TYPE^})"

    if [[ "$CURRENT_USER_TYPE" == "premium" ]]; then
        choice=$(gum choose --height 10 \
            "Add Expense" \
            "View Expenses" \
            "Monthly Summary" \
            "Reports" \
            "Manage Categories" \
            "Budgets" \
            "Recurring Expenses" \
            "Income" \
            "Export Data" \
            "Backup/Restore" \
            "Help" \
            "Logout")
    else
        choice=$(gum choose \
            "Add Expense" \
            "View Expenses" \
            "Monthly Summary" \
            "Manage Categories" \
            "Help" \
            "Logout")
    fi

    case "$choice" in
        "Add Expense")
            add_expense
            ;;
        "View Expenses")
            view_expenses
            ;;
        "Monthly Summary")
            monthly_summary
            ;;
        "Reports")
            detailed_reports
            ;;
        "Manage Categories")
            manage_categories
            ;;
        "Budgets")
            manage_budgets
            ;;
        "Recurring Expenses")
            manage_recurring
            ;;
        "Income")
            manage_income
            ;;
        "Export Data")
            export_data
            ;;
        "Backup/Restore")
            backup_restore
            ;;
        "Help")
            show_help
            ;;
        "Logout")
            success "Logging out. Goodbye, $CURRENT_FIRST_NAME!"
            break
            ;;
        *)
            error "Invalid choice, try again!"
            read -rp "Press Enter to continue..."
            ;;
    esac
done
