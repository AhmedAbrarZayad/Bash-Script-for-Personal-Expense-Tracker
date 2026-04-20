#!/bin/bash

FREE_EXPENSE_LIMIT=50

add_expense() {
    clear
    gum style --border rounded --padding "1 2" "Add New Expense"
    echo ""

    # Check free user limit
    if [[ "$CURRENT_USER_TYPE" == "free" ]]; then
        count=$(sqlite3 "$db" "SELECT COUNT(*) FROM expenses WHERE user_id = $CURRENT_USER_ID;")
        if [[ "$count" -ge $FREE_EXPENSE_LIMIT ]]; then
            error "You've reached the $FREE_EXPENSE_LIMIT expense limit for free accounts."
            info "Upgrade to premium for unlimited expense storage."
            read -rp "Press Enter to go back..."
            return
        fi
    fi

    # Date
    default_date=$(date +%Y-%m-%d)
    read -rp "Date [$default_date]: " expense_date
    expense_date="${expense_date:-$default_date}"
    expense_date=$(echo "$expense_date" | tr -d "'\"")

    # Amount
    while true; do
        read -rp "Amount: " amount
        if [[ "$amount" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]]; then
            break
        else
            error "Please enter a valid amount (e.g., 25.50)"
        fi
    done

    # Category
    echo ""
    info "Select a category:"
    local cat_names=()
    local cat_ids=()
    while IFS='|' read -r id name; do
        cat_ids+=("$id")
        cat_names+=("$name")
    done < <(get_user_categories)

    if [[ ${#cat_names[@]} -eq 0 ]]; then
        error "No categories available."
        read -rp "Press Enter to go back..."
        return
    fi

    selected_cat=$(gum choose "${cat_names[@]}")
    category_id=""
    for i in "${!cat_names[@]}"; do
        if [[ "${cat_names[$i]}" == "$selected_cat" ]]; then
            category_id="${cat_ids[$i]}"
            break
        fi
    done

    # Description
    read -rp "Description (optional): " description
    description=$(echo "$description" | tr -d "'\"")

    # Insert
    sqlite3 "$db" "INSERT INTO expenses (user_id, date, amount, category_id, description)
        VALUES ($CURRENT_USER_ID, '$expense_date', $amount, $category_id, '$description');"

    if [[ $? -eq 0 ]]; then
        success "Expense of $amount added successfully!"
        # Show budget warning
        _check_expense_budget_warning "$category_id"
    else
        error "Failed to add expense. Please try again."
    fi

    read -rp "Press Enter to continue..."
}

# Internal: show budget warning after adding expense
_check_expense_budget_warning() {
    local cat_id="$1"
    local cur_month=$(( 10#$(date +%m) ))
    local cur_year=$(date +%Y)
    local cur_month_str=$(date +%m)

    local total_spent
    total_spent=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM expenses
        WHERE user_id = $CURRENT_USER_ID
        AND strftime('%m', date) = '$cur_month_str'
        AND strftime('%Y', date) = '$cur_year';")

    # Check category budget
    if [[ -n "$cat_id" ]]; then
        local cat_budget
        cat_budget=$(sqlite3 "$db" "SELECT amount FROM budgets
            WHERE user_id = $CURRENT_USER_ID AND category_id = $cat_id
            AND month = $cur_month AND year = $cur_year LIMIT 1;")
        if [[ -n "$cat_budget" && "$cat_budget" != "0" ]]; then
            local cat_name
            cat_name=$(sqlite3 "$db" "SELECT name FROM categories WHERE id = $cat_id LIMIT 1;")
            local spent
            spent=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM expenses
                WHERE user_id = $CURRENT_USER_ID AND category_id = $cat_id
                AND strftime('%m', date) = '$cur_month_str'
                AND strftime('%Y', date) = '$cur_year';")
            local pct
            pct=$(echo "scale=1; $spent * 100 / $cat_budget" | bc 2>/dev/null)
            if (( $(echo "$pct >= 100" | bc -l 2>/dev/null || echo 0) )); then
                error "  BUDGET ALERT: Over budget for $cat_name! Spent $spent / $cat_budget"
            elif (( $(echo "$pct >= 85" | bc -l 2>/dev/null || echo 0) )); then
                info "  BUDGET WARNING: At ${pct}% of $cat_name budget ($spent / $cat_budget)"
            fi
        fi
    fi

    # Check overall budget
    local overall_budget
    overall_budget=$(sqlite3 "$db" "SELECT amount FROM budgets
        WHERE user_id = $CURRENT_USER_ID AND category_id IS NULL
        AND month = $cur_month AND year = $cur_year LIMIT 1;")
    if [[ -n "$overall_budget" && "$overall_budget" != "0" ]]; then
        local pct
        pct=$(echo "scale=1; $total_spent * 100 / $overall_budget" | bc 2>/dev/null)
        if (( $(echo "$pct >= 100" | bc -l 2>/dev/null || echo 0) )); then
            error "  BUDGET ALERT: Over overall monthly budget! Spent $total_spent / $overall_budget"
        elif (( $(echo "$pct >= 85" | bc -l 2>/dev/null || echo 0) )); then
            info "  BUDGET WARNING: At ${pct}% of overall monthly budget ($total_spent / $overall_budget)"
        fi
    fi

    # Check income
    local total_income
    total_income=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM income
        WHERE user_id = $CURRENT_USER_ID
        AND strftime('%m', date) = '$cur_month_str'
        AND strftime('%Y', date) = '$cur_year';")
    if [[ -n "$total_income" && "$total_income" != "0" ]]; then
        local pct_income
        pct_income=$(echo "scale=1; $total_spent * 100 / $total_income" | bc 2>/dev/null)
        if (( $(echo "$pct_income >= 100" | bc -l 2>/dev/null || echo 0) )); then
            error "  INCOME ALERT: Expenses exceed monthly income! Spent $total_spent / $total_income"
        elif (( $(echo "$pct_income >= 85" | bc -l 2>/dev/null || echo 0) )); then
            info "  INCOME WARNING: At ${pct_income}% of monthly income ($total_spent / $total_income)"
        fi
    fi
}

view_expenses() {
    clear
    gum style --border rounded --padding "1 2" "View Expenses"
    echo ""

    local where_clause="e.user_id = $CURRENT_USER_ID"
    local filter_label="All Expenses"

    if [[ "$CURRENT_USER_TYPE" == "premium" ]]; then
        filter=$(gum choose "All Expenses" "By Category" "By Date Range" "By Amount" "By Keyword" "Cancel")
    else
        filter=$(gum choose "All Expenses" "By Category" "By Date Range" "Cancel")
    fi

    case "$filter" in
        "Cancel")
            return
            ;;
        "By Category")
            local cat_names=()
            local cat_ids=()
            while IFS='|' read -r id name; do
                cat_ids+=("$id")
                cat_names+=("$name")
            done < <(get_user_categories)
            selected_cat=$(gum choose "${cat_names[@]}")
            for i in "${!cat_names[@]}"; do
                if [[ "${cat_names[$i]}" == "$selected_cat" ]]; then
                    cat_id="${cat_ids[$i]}"
                    break
                fi
            done
            where_clause="$where_clause AND e.category_id = $cat_id"
            filter_label="Category: $selected_cat"
            ;;
        "By Date Range")
            read -rp "Start date (YYYY-MM-DD): " start_date
            read -rp "End date (YYYY-MM-DD): " end_date
            start_date=$(echo "$start_date" | tr -d "'\"")
            end_date=$(echo "$end_date" | tr -d "'\"")
            where_clause="$where_clause AND e.date BETWEEN '$start_date' AND '$end_date'"
            filter_label="$start_date to $end_date"
            ;;
        "By Amount")
            read -rp "Min amount (leave blank to skip): " min_amount
            read -rp "Max amount (leave blank to skip): " max_amount
            [[ -n "$min_amount" && "$min_amount" =~ ^[0-9]+(\.[0-9]+)?$ ]] && where_clause="$where_clause AND e.amount >= $min_amount"
            [[ -n "$max_amount" && "$max_amount" =~ ^[0-9]+(\.[0-9]+)?$ ]] && where_clause="$where_clause AND e.amount <= $max_amount"
            filter_label="Amount filter"
            ;;
        "By Keyword")
            read -rp "Search keyword: " keyword
            keyword=$(echo "$keyword" | tr -d "'\"")
            where_clause="$where_clause AND e.description LIKE '%$keyword%'"
            filter_label="Search: $keyword"
            ;;
    esac

    clear
    gum style --border rounded --padding "1 2" "Expenses — $filter_label"
    echo ""

    printf "%-5s %-12s %-15s %10s  %-30s\n" "ID" "Date" "Category" "Amount" "Description"
    printf "%s\n" "--------------------------------------------------------------------------------"

    local has_results=false
    while IFS='|' read -r id date cat amount desc; do
        printf "%-5s %-12s %-15s %10.2f  %-30s\n" "$id" "$date" "$cat" "$amount" "$desc"
        has_results=true
    done < <(sqlite3 "$db" "SELECT e.id, e.date, COALESCE(c.name,'Uncategorized'), e.amount, COALESCE(e.description,'')
        FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
        WHERE $where_clause ORDER BY e.date DESC;")

    if [[ "$has_results" == false ]]; then
        echo ""
        info "No expenses found."
    fi

    local total
    total=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2), 0) FROM expenses e WHERE $where_clause;")
    echo ""
    printf "%s\n" "--------------------------------------------------------------------------------"
    printf "%-34s %10.2f\n" "Total:" "$total"
    echo ""

    if gum confirm "Edit or delete an expense?"; then
        action=$(gum choose "Edit" "Delete" "Cancel")
        case "$action" in
            "Edit")
                read -rp "Enter expense ID to edit: " edit_id
                if [[ "$edit_id" =~ ^[0-9]+$ ]]; then
                    edit_expense "$edit_id"
                fi
                ;;
            "Delete")
                read -rp "Enter expense ID to delete: " del_id
                if [[ "$del_id" =~ ^[0-9]+$ ]]; then
                    exists=$(sqlite3 "$db" "SELECT COUNT(*) FROM expenses WHERE id = $del_id AND user_id = $CURRENT_USER_ID;")
                    if [[ "$exists" -eq 1 ]]; then
                        sqlite3 "$db" "DELETE FROM expenses WHERE id = $del_id AND user_id = $CURRENT_USER_ID;"
                        success "Expense #$del_id deleted."
                    else
                        error "Expense not found."
                    fi
                fi
                ;;
        esac
    fi

    read -rp "Press Enter to continue..."
}

delete_expense() {
    clear
    gum style --border rounded --padding "1 2" "Delete Expense"
    echo ""
    info "Recent expenses (last 20):"
    echo ""

    printf "%-5s %-12s %-15s %10s  %-30s\n" "ID" "Date" "Category" "Amount" "Description"
    printf "%s\n" "--------------------------------------------------------------------------------"

    local has_results=false
    while IFS='|' read -r id date cat amount desc; do
        printf "%-5s %-12s %-15s %10.2f  %-30s\n" "$id" "$date" "$cat" "$amount" "$desc"
        has_results=true
    done < <(sqlite3 "$db" "SELECT e.id, e.date, COALESCE(c.name,'Uncategorized'), e.amount, COALESCE(e.description,'')
        FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
        WHERE e.user_id = $CURRENT_USER_ID ORDER BY e.date DESC LIMIT 20;")

    if [[ "$has_results" == false ]]; then
        echo ""
        info "No expenses to delete."
        read -rp "Press Enter to go back..."
        return
    fi

    echo ""
    read -rp "Enter expense ID to delete (or press Enter to cancel): " del_id
    [[ -z "$del_id" ]] && return

    if [[ ! "$del_id" =~ ^[0-9]+$ ]]; then
        error "Invalid ID."
        read -rp "Press Enter to go back..."
        return
    fi

    exists=$(sqlite3 "$db" "SELECT COUNT(*) FROM expenses WHERE id = $del_id AND user_id = $CURRENT_USER_ID;")
    if [[ "$exists" -eq 1 ]]; then
        sqlite3 "$db" "DELETE FROM expenses WHERE id = $del_id AND user_id = $CURRENT_USER_ID;"
        success "Expense #$del_id deleted."
    else
        error "Expense not found."
    fi

    read -rp "Press Enter to continue..."
}

edit_expense() {
    local expense_id="$1"

    if [[ -z "$expense_id" ]]; then
        error "Expense ID required."
        return
    fi

    # Get current expense
    local current
    current=$(sqlite3 "$db" "SELECT e.date, e.amount, COALESCE(e.category_id,''), COALESCE(e.description,'') FROM expenses e WHERE e.id = $expense_id AND e.user_id = $CURRENT_USER_ID;")

    if [[ -z "$current" ]]; then
        error "Expense not found."
        return
    fi

    IFS='|' read -r current_date current_amount current_cat_id current_desc <<< "$current"

    clear
    gum style --border rounded --padding "1 2" "Edit Expense #$expense_id"
    echo ""

    # Date
    read -rp "Date [$current_date]: " expense_date
    expense_date="${expense_date:-$current_date}"
    expense_date=$(echo "$expense_date" | tr -d "'\"")

    # Amount
    read -rp "Amount [$current_amount]: " amount
    amount="${amount:-$current_amount}"
    if [[ ! "$amount" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]]; then
        error "Invalid amount."
        return
    fi

    # Category
    local cat_names=()
    local cat_ids=()
    while IFS='|' read -r id name; do
        cat_ids+=("$id")
        cat_names+=("$name")
    done < <(get_user_categories)

    # Find current category name
    local current_cat_name="Uncategorized"
    if [[ -n "$current_cat_id" ]]; then
        current_cat_name=$(sqlite3 "$db" "SELECT name FROM categories WHERE id = $current_cat_id;")
    fi

    selected_cat=$(gum choose "${cat_names[@]}" --header "Current: $current_cat_name")

    local category_id=""
    for i in "${!cat_names[@]}"; do
        if [[ "${cat_names[$i]}" == "$selected_cat" ]]; then
            category_id="${cat_ids[$i]}"
            break
        fi
    done

    # Description
    read -rp "Description [$current_desc]: " description
    description="${description:-$current_desc}"
    description=$(echo "$description" | tr -d "'\"")

    # Update
    sqlite3 "$db" "UPDATE expenses SET date = '$expense_date', amount = $amount, category_id = ${category_id:-NULL}, description = '$description' WHERE id = $expense_id AND user_id = $CURRENT_USER_ID;"

    if [[ $? -eq 0 ]]; then
        success "Expense #$expense_id updated successfully!"
        # Show budget warning
        _check_expense_budget_warning "$category_id"
    else
        error "Failed to update expense."
    fi

    read -rp "Press Enter to continue..."
}
