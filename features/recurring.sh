#!/bin/bash

# Auto-apply any due recurring expenses on login
apply_recurring_expenses() {
    local today_day
    today_day=$(( 10#$(date +%d) ))
    local today
    today=$(date +%Y-%m-%d)

    local applied=0
    while IFS='|' read -r rec_id amount cat_id description; do
        sqlite3 "$db" "INSERT INTO expenses (user_id, date, amount, category_id, description)
            VALUES ($CURRENT_USER_ID, '$today', $amount, $([[ -z "$cat_id" ]] && echo 'NULL' || echo $cat_id), 'Recurring: $description');"
        sqlite3 "$db" "UPDATE recurring_expenses SET last_applied = '$today' WHERE id = $rec_id;"
        applied=$(( applied + 1 ))
    done < <(sqlite3 "$db" "SELECT id, amount, COALESCE(category_id,''), description
        FROM recurring_expenses
        WHERE user_id = $CURRENT_USER_ID
        AND CAST(strftime('%d', 'now') AS INTEGER) >= day_of_month
        AND (last_applied IS NULL OR strftime('%Y-%m', last_applied) != strftime('%Y-%m', 'now'));")

    if [[ "$applied" -gt 0 ]]; then
        info "  $applied recurring expense(s) applied for this month."
    fi
}

manage_recurring() {
    while true; do
        clear
        gum style --border rounded --padding "1 2" "Recurring Expenses"
        echo ""

        choice=$(gum choose "View Recurring Expenses" "Add Recurring Expense" "Delete Recurring Expense" "Back")

        case "$choice" in
            "View Recurring Expenses")
                view_recurring
                ;;
            "Add Recurring Expense")
                add_recurring
                ;;
            "Delete Recurring Expense")
                delete_recurring
                ;;
            "Back")
                break
                ;;
        esac
    done
}

view_recurring() {
    clear
    gum style --border rounded --padding "1 2" "Recurring Expenses"
    echo ""

    local count
    count=$(sqlite3 "$db" "SELECT COUNT(*) FROM recurring_expenses WHERE user_id = $CURRENT_USER_ID;")

    if [[ "$count" -eq 0 ]]; then
        info "No recurring expenses set up."
        echo "  Use 'Add Recurring Expense' to add monthly subscriptions."
        echo ""
        read -rp "Press Enter to go back..."
        return
    fi

    printf "  %-5s %-25s %10s  %-15s  %-4s  %s\n" "ID" "Description" "Amount" "Category" "Day" "Last Applied"
    printf "  %s\n" "$(printf '%.0s-' {1..75})"

    while IFS='|' read -r id desc amount cat day last; do
        printf "  %-5s %-25s %10.2f  %-15s  %-4s  %s\n" "$id" "$desc" "$amount" "$cat" "$day" "${last:-Never}"
    done < <(sqlite3 "$db" "SELECT r.id, r.description, r.amount, COALESCE(c.name,'None'), r.day_of_month, COALESCE(r.last_applied,'')
        FROM recurring_expenses r LEFT JOIN categories c ON r.category_id = c.id
        WHERE r.user_id = $CURRENT_USER_ID ORDER BY r.day_of_month;")

    echo ""
    read -rp "Press Enter to go back..."
}

add_recurring() {
    clear
    gum style --border rounded --padding "1 2" "Add Recurring Expense"
    echo ""

    read -rp "Description (e.g., Netflix, Rent): " description
    description=$(echo "$description" | tr -d "'\"")
    if [[ -z "$description" ]]; then
        error "Description cannot be empty."
        read -rp "Press Enter to go back..."
        return
    fi

    while true; do
        read -rp "Monthly amount: " amount
        if [[ "$amount" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]]; then
            break
        else
            error "Please enter a valid amount."
        fi
    done

    while true; do
        read -rp "Day of month to apply (1-28): " day_of_month
        if [[ "$day_of_month" =~ ^[0-9]+$ && "$day_of_month" -ge 1 && "$day_of_month" -le 28 ]]; then
            break
        else
            error "Please enter a day between 1 and 28."
        fi
    done

    echo ""
    info "Select a category:"
    local cat_names=()
    local cat_ids=()
    while IFS='|' read -r id name; do
        cat_ids+=("$id")
        cat_names+=("$name")
    done < <(get_user_categories)
    cat_names+=("None")

    selected_cat=$(gum choose "${cat_names[@]}")
    local category_id="NULL"
    if [[ "$selected_cat" != "None" ]]; then
        for i in "${!cat_names[@]}"; do
            if [[ "${cat_names[$i]}" == "$selected_cat" ]]; then
                category_id="${cat_ids[$i]}"
                break
            fi
        done
    fi

    sqlite3 "$db" "INSERT INTO recurring_expenses (user_id, amount, category_id, description, day_of_month)
        VALUES ($CURRENT_USER_ID, $amount, $category_id, '$description', $day_of_month);"

    success "Recurring expense '$description' ($amount/month on day $day_of_month) added."
    read -rp "Press Enter to continue..."
}

delete_recurring() {
    clear
    gum style --border rounded --padding "1 2" "Delete Recurring Expense"
    echo ""

    local rec_names=()
    local rec_ids=()
    while IFS='|' read -r id desc amount; do
        rec_ids+=("$id")
        rec_names+=("$desc ($amount/mo)")
    done < <(sqlite3 "$db" "SELECT id, description, amount FROM recurring_expenses
        WHERE user_id = $CURRENT_USER_ID ORDER BY description;")

    if [[ ${#rec_names[@]} -eq 0 ]]; then
        info "No recurring expenses to delete."
        read -rp "Press Enter to go back..."
        return
    fi

    rec_names+=("Cancel")
    selected=$(gum choose "${rec_names[@]}")
    [[ "$selected" == "Cancel" ]] && return

    local del_id=""
    for i in "${!rec_names[@]}"; do
        if [[ "${rec_names[$i]}" == "$selected" ]]; then
            del_id="${rec_ids[$i]}"
            break
        fi
    done
    [[ -z "$del_id" ]] && return

    sqlite3 "$db" "DELETE FROM recurring_expenses WHERE id = $del_id AND user_id = $CURRENT_USER_ID;"
    success "Recurring expense deleted."
    read -rp "Press Enter to continue..."
}
