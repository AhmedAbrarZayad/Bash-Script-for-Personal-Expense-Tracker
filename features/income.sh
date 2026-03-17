#!/bin/bash

manage_income() {
    while true; do
        clear
        gum style --border rounded --padding "1 2" "Income Tracking"
        echo ""

        choice=$(gum choose "View Income & Net Savings" "Add Income" "Delete Income" "Back")

        case "$choice" in
            "View Income & Net Savings")
                view_income
                ;;
            "Add Income")
                add_income
                ;;
            "Delete Income")
                delete_income
                ;;
            "Back")
                break
                ;;
        esac
    done
}

view_income() {
    clear
    gum style --border rounded --padding "1 2" "Income & Net Savings"
    echo ""

    local cur_month_str cur_year month_name
    cur_month_str=$(date +%m)
    cur_year=$(date +%Y)
    month_name=$(date +%B)

    info "=== $month_name $cur_year ==="
    echo ""

    local total_income total_expenses net
    total_income=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM income
        WHERE user_id = $CURRENT_USER_ID
        AND strftime('%m', date) = '$cur_month_str'
        AND strftime('%Y', date) = '$cur_year';")
    total_expenses=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM expenses
        WHERE user_id = $CURRENT_USER_ID
        AND strftime('%m', date) = '$cur_month_str'
        AND strftime('%Y', date) = '$cur_year';")
    net=$(echo "scale=2; $total_income - $total_expenses" | bc 2>/dev/null || echo "0")

    printf "  %-28s %10.2f\n" "Total income this month:" "$total_income"
    printf "  %-28s %10.2f\n" "Total expenses this month:" "$total_expenses"
    printf "  %s\n" "$(printf '%.0s-' {1..40})"
    printf "  %-28s %10.2f\n" "Net savings:" "$net"
    echo ""

    local count
    count=$(sqlite3 "$db" "SELECT COUNT(*) FROM income WHERE user_id = $CURRENT_USER_ID
        AND strftime('%m', date) = '$cur_month_str' AND strftime('%Y', date) = '$cur_year';")

    if [[ "$count" -gt 0 ]]; then
        info "Income entries this month:"
        echo ""
        printf "  %-5s %-12s %-20s %10s  %-25s\n" "ID" "Date" "Source" "Amount" "Description"
        printf "  %s\n" "$(printf '%.0s-' {1..77})"

        while IFS='|' read -r id date source amount desc; do
            printf "  %-5s %-12s %-20s %10.2f  %-25s\n" "$id" "$date" "$source" "$amount" "$desc"
        done < <(sqlite3 "$db" "SELECT id, date, COALESCE(source,''), amount, COALESCE(description,'')
            FROM income WHERE user_id = $CURRENT_USER_ID
            AND strftime('%m', date) = '$cur_month_str'
            AND strftime('%Y', date) = '$cur_year'
            ORDER BY date DESC;")
    else
        info "No income entries for this month."
    fi

    echo ""
    read -rp "Press Enter to go back..."
}

add_income() {
    clear
    gum style --border rounded --padding "1 2" "Add Income"
    echo ""

    local default_date
    default_date=$(date +%Y-%m-%d)
    read -rp "Date [$default_date]: " income_date
    income_date="${income_date:-$default_date}"
    income_date=$(echo "$income_date" | tr -d "'\"")

    while true; do
        read -rp "Amount: " amount
        if [[ "$amount" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]]; then
            break
        else
            error "Please enter a valid amount."
        fi
    done

    read -rp "Source (e.g., Salary, Freelance): " source
    source=$(echo "$source" | tr -d "'\"")

    read -rp "Description (optional): " description
    description=$(echo "$description" | tr -d "'\"")

    sqlite3 "$db" "INSERT INTO income (user_id, date, amount, source, description)
        VALUES ($CURRENT_USER_ID, '$income_date', $amount, '$source', '$description');"

    if [[ $? -eq 0 ]]; then
        success "Income of $amount added successfully!"
    else
        error "Failed to add income."
    fi

    read -rp "Press Enter to continue..."
}

delete_income() {
    clear
    gum style --border rounded --padding "1 2" "Delete Income Entry"
    echo ""

    info "Recent income entries (last 20):"
    echo ""
    printf "  %-5s %-12s %-20s %10s\n" "ID" "Date" "Source" "Amount"
    printf "  %s\n" "$(printf '%.0s-' {1..52})"

    local has_results=false
    while IFS='|' read -r id date source amount; do
        printf "  %-5s %-12s %-20s %10.2f\n" "$id" "$date" "$source" "$amount"
        has_results=true
    done < <(sqlite3 "$db" "SELECT id, date, COALESCE(source,''), amount FROM income
        WHERE user_id = $CURRENT_USER_ID ORDER BY date DESC LIMIT 20;")

    if [[ "$has_results" == false ]]; then
        echo ""
        info "No income entries to delete."
        read -rp "Press Enter to go back..."
        return
    fi

    echo ""
    read -rp "Enter income ID to delete (or press Enter to cancel): " del_id
    [[ -z "$del_id" ]] && return

    if [[ ! "$del_id" =~ ^[0-9]+$ ]]; then
        error "Invalid ID."
        read -rp "Press Enter to go back..."
        return
    fi

    local exists
    exists=$(sqlite3 "$db" "SELECT COUNT(*) FROM income WHERE id = $del_id AND user_id = $CURRENT_USER_ID;")
    if [[ "$exists" -eq 1 ]]; then
        sqlite3 "$db" "DELETE FROM income WHERE id = $del_id AND user_id = $CURRENT_USER_ID;"
        success "Income entry #$del_id deleted."
    else
        error "Entry not found."
    fi

    read -rp "Press Enter to continue..."
}
