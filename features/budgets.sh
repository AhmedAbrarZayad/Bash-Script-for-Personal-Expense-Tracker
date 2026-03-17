#!/bin/bash

manage_budgets() {
    while true; do
        clear
        gum style --border rounded --padding "1 2" "Budget Management"
        echo ""

        choice=$(gum choose "View Budgets" "Set Overall Budget" "Set Category Budget" "Delete Budget" "Back")

        case "$choice" in
            "View Budgets")
                view_budgets
                ;;
            "Set Overall Budget")
                set_overall_budget
                ;;
            "Set Category Budget")
                set_category_budget
                ;;
            "Delete Budget")
                delete_budget
                ;;
            "Back")
                break
                ;;
        esac
    done
}

view_budgets() {
    clear
    gum style --border rounded --padding "1 2" "Your Budgets"
    echo ""

    local cur_month cur_year month_name
    cur_month=$(( 10#$(date +%m) ))
    cur_year=$(date +%Y)
    month_name=$(date +%B)

    info "=== $month_name $cur_year ==="
    echo ""

    local count
    count=$(sqlite3 "$db" "SELECT COUNT(*) FROM budgets
        WHERE user_id = $CURRENT_USER_ID AND month = $cur_month AND year = $cur_year;")

    if [[ "$count" -eq 0 ]]; then
        info "No budgets set for this month."
        echo "  Use 'Set Overall Budget' or 'Set Category Budget' to get started."
        echo ""
        read -rp "Press Enter to go back..."
        return
    fi

    printf "  %-20s %10s %10s %10s  %s\n" "Category" "Budget" "Spent" "%" "Status"
    printf "  %s\n" "$(printf '%.0s-' {1..62})"

    local cur_month_str
    cur_month_str=$(date +%m)

    while IFS='|' read -r cat_name budget_amount spent; do
        local pct status
        if (( $(echo "$budget_amount > 0" | bc -l 2>/dev/null || echo 0) )); then
            pct=$(echo "scale=1; $spent * 100 / $budget_amount" | bc 2>/dev/null || echo "0")
        else
            pct="0.0"
        fi
        if (( $(echo "$pct >= 100" | bc -l 2>/dev/null || echo 0) )); then
            status="OVER BUDGET"
        elif (( $(echo "$pct >= 85" | bc -l 2>/dev/null || echo 0) )); then
            status="WARNING"
        else
            status="OK"
        fi
        printf "  %-20s %10.2f %10.2f %9.1f%%  %s\n" "$cat_name" "$budget_amount" "$spent" "$pct" "$status"
    done < <(sqlite3 "$db" "
        SELECT
            CASE WHEN b.category_id IS NULL THEN 'Overall' ELSE c.name END as cat_name,
            b.amount,
            (SELECT COALESCE(ROUND(SUM(e.amount),2),0) FROM expenses e
             WHERE e.user_id = b.user_id
             AND strftime('%m', e.date) = '$(date +%m)'
             AND strftime('%Y', e.date) = '$cur_year'
             AND (b.category_id IS NULL OR e.category_id = b.category_id)) as spent
        FROM budgets b
        LEFT JOIN categories c ON b.category_id = c.id
        WHERE b.user_id = $CURRENT_USER_ID AND b.month = $cur_month AND b.year = $cur_year
        ORDER BY cat_name;")

    echo ""
    read -rp "Press Enter to go back..."
}

set_overall_budget() {
    _set_budget "" "Overall"
}

set_category_budget() {
    local cat_names=()
    local cat_ids=()
    while IFS='|' read -r id name; do
        cat_ids+=("$id")
        cat_names+=("$name")
    done < <(get_user_categories)
    cat_names+=("Cancel")

    selected=$(gum choose "${cat_names[@]}")
    [[ "$selected" == "Cancel" ]] && return

    local sel_id=""
    for i in "${!cat_names[@]}"; do
        if [[ "${cat_names[$i]}" == "$selected" ]]; then
            sel_id="${cat_ids[$i]}"
            break
        fi
    done

    [[ -z "$sel_id" ]] && return
    _set_budget "$sel_id" "$selected"
}

_set_budget() {
    local cat_id="$1"
    local cat_name="$2"
    clear
    gum style --border rounded --padding "1 2" "Set Budget: $cat_name"
    echo ""

    local cur_month cur_year
    cur_month=$(( 10#$(date +%m) ))
    cur_year=$(date +%Y)

    read -rp "Monthly budget amount for $cat_name: " budget_amount
    if [[ ! "$budget_amount" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]]; then
        error "Invalid amount."
        read -rp "Press Enter to go back..."
        return
    fi

    local existing
    if [[ -z "$cat_id" ]]; then
        existing=$(sqlite3 "$db" "SELECT id FROM budgets
            WHERE user_id = $CURRENT_USER_ID AND category_id IS NULL
            AND month = $cur_month AND year = $cur_year LIMIT 1;")
        if [[ -n "$existing" ]]; then
            sqlite3 "$db" "UPDATE budgets SET amount = $budget_amount WHERE id = $existing;"
        else
            sqlite3 "$db" "INSERT INTO budgets (user_id, category_id, amount, month, year)
                VALUES ($CURRENT_USER_ID, NULL, $budget_amount, $cur_month, $cur_year);"
        fi
    else
        existing=$(sqlite3 "$db" "SELECT id FROM budgets
            WHERE user_id = $CURRENT_USER_ID AND category_id = $cat_id
            AND month = $cur_month AND year = $cur_year LIMIT 1;")
        if [[ -n "$existing" ]]; then
            sqlite3 "$db" "UPDATE budgets SET amount = $budget_amount WHERE id = $existing;"
        else
            sqlite3 "$db" "INSERT INTO budgets (user_id, category_id, amount, month, year)
                VALUES ($CURRENT_USER_ID, $cat_id, $budget_amount, $cur_month, $cur_year);"
        fi
    fi

    success "Budget for '$cat_name' set to $budget_amount for $(date +%B) $cur_year."
    read -rp "Press Enter to continue..."
}

delete_budget() {
    clear
    gum style --border rounded --padding "1 2" "Delete Budget"
    echo ""

    local cur_month cur_year
    cur_month=$(( 10#$(date +%m) ))
    cur_year=$(date +%Y)

    local budget_names=()
    local budget_ids=()
    while IFS='|' read -r id name; do
        budget_ids+=("$id")
        budget_names+=("$name")
    done < <(sqlite3 "$db" "SELECT b.id, CASE WHEN b.category_id IS NULL THEN 'Overall' ELSE c.name END
        FROM budgets b LEFT JOIN categories c ON b.category_id = c.id
        WHERE b.user_id = $CURRENT_USER_ID AND b.month = $cur_month AND b.year = $cur_year;")

    if [[ ${#budget_names[@]} -eq 0 ]]; then
        info "No budgets set for this month."
        read -rp "Press Enter to go back..."
        return
    fi

    budget_names+=("Cancel")
    selected=$(gum choose "${budget_names[@]}")
    [[ "$selected" == "Cancel" ]] && return

    local del_id=""
    for i in "${!budget_names[@]}"; do
        if [[ "${budget_names[$i]}" == "$selected" ]]; then
            del_id="${budget_ids[$i]}"
            break
        fi
    done
    [[ -z "$del_id" ]] && return

    sqlite3 "$db" "DELETE FROM budgets WHERE id = $del_id AND user_id = $CURRENT_USER_ID;"
    success "Budget for '$selected' deleted."
    read -rp "Press Enter to continue..."
}
