#!/bin/bash

show_help() {
    clear
    gum style --border rounded --padding "1 2" "Help & Commands"
    echo ""

    info "CORE FEATURES (All Users)"
    echo ""
    printf "  %-22s %s\n" "Add Expense" "Record a new expense (date, amount, category, description)"
    printf "  %-22s %s\n" "View Expenses" "List expenses with filters (date range, category)"
    printf "  %-22s %s\n" "Monthly Summary" "View total spending and category breakdown for this month"
    printf "  %-22s %s\n" "Manage Categories" "View available expense categories"
    printf "  %-22s %s\n" "Help" "Show this help screen"
    printf "  %-22s %s\n" "Logout" "Exit the application"
    echo ""

    if [[ "$CURRENT_USER_TYPE" == "premium" ]]; then
        info "PREMIUM FEATURES"
        echo ""
        printf "  %-22s %s\n" "Reports" "Category breakdown, month-to-month trends, yearly summary"
        printf "  %-22s %s\n" "Budgets" "Set monthly budgets per category with alerts at 85%/100%"
        printf "  %-22s %s\n" "Recurring Expenses" "Auto-apply monthly bills/subscriptions each month"
        printf "  %-22s %s\n" "Income" "Track income sources and calculate net monthly savings"
        printf "  %-22s %s\n" "Export Data" "Export all expenses to CSV or formatted plain text"
        printf "  %-22s %s\n" "Backup/Restore" "Save and restore database snapshots"
        echo ""
        info "FREE PLAN LIMITS (not applicable to your account)"
        echo "  - Max 50 expenses stored"
        echo "  - 5 predefined categories only"
        echo "  - Monthly summary only (no detailed reports)"
    else
        info "FREE PLAN LIMITS"
        echo ""
        printf "  %-22s %s\n" "Expense storage" "Maximum 50 expenses"
        printf "  %-22s %s\n" "Categories" "5 predefined (Food, Transport, Bills, Shopping, Other)"
        printf "  %-22s %s\n" "Reports" "Monthly summary only"
        echo ""
        info "UPGRADE TO PREMIUM FOR"
        echo ""
        echo "  - Unlimited expense storage"
        echo "  - Custom categories"
        echo "  - Monthly budget tracking with alerts"
        echo "  - Detailed reports (category breakdown, trends, yearly)"
        echo "  - Export to CSV or text"
        echo "  - Income tracking & net savings"
        echo "  - Recurring expenses (auto-applied monthly)"
        echo "  - Data backup & restore"
    fi

    echo ""
    info "TIPS"
    echo "  - Dates should be in YYYY-MM-DD format"
    echo "  - Leave date blank when adding expense to use today's date"
    echo "  - Press Enter (blank) to cancel most prompts"
    echo ""
    read -rp "Press Enter to go back..."
}
