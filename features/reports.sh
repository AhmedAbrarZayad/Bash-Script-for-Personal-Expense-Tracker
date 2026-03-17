#!/bin/bash

monthly_summary() {
    clear
    gum style --border rounded --padding "1 2" "Monthly Summary"
    echo ""

    local cur_month_str cur_year month_name cur_month_int
    cur_month_str=$(date +%m)
    cur_year=$(date +%Y)
    month_name=$(date +%B)
    cur_month_int=$(( 10#$cur_month_str ))

    info "=== $month_name $cur_year ==="
    echo ""

    local total
    total=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2), 0) FROM expenses
        WHERE user_id = $CURRENT_USER_ID
        AND strftime('%m', date) = '$cur_month_str'
        AND strftime('%Y', date) = '$cur_year';")

    printf "  %-28s %10.2f\n" "Total spent this month:" "$total"
    echo ""

    info "By category:"
    echo ""
    printf "  %-20s %10s\n" "Category" "Amount"
    printf "  %s\n" "$(printf '%.0s-' {1..32})"

    while IFS='|' read -r cat amount; do
        printf "  %-20s %10.2f\n" "$cat" "$amount"
    done < <(sqlite3 "$db" "SELECT COALESCE(c.name,'Uncategorized'), ROUND(SUM(e.amount),2)
        FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
        WHERE e.user_id = $CURRENT_USER_ID
        AND strftime('%m', e.date) = '$cur_month_str'
        AND strftime('%Y', e.date) = '$cur_year'
        GROUP BY c.name ORDER BY SUM(e.amount) DESC;")

    # Budget status for premium users
    if [[ "$CURRENT_USER_TYPE" == "premium" ]]; then
        local overall_budget
        overall_budget=$(sqlite3 "$db" "SELECT amount FROM budgets
            WHERE user_id = $CURRENT_USER_ID AND category_id IS NULL
            AND month = $cur_month_int AND year = $cur_year LIMIT 1;")

        if [[ -n "$overall_budget" && "$overall_budget" != "0" ]]; then
            echo ""
            local pct
            pct=$(echo "scale=1; $total * 100 / $overall_budget" | bc 2>/dev/null || echo "0")
            if (( $(echo "$pct >= 100" | bc -l 2>/dev/null || echo 0) )); then
                error "  OVER BUDGET! Spent $total of budget $overall_budget (${pct}%)"
            elif (( $(echo "$pct >= 85" | bc -l 2>/dev/null || echo 0) )); then
                info "  WARNING: At ${pct}% of monthly budget ($total / $overall_budget)"
            else
                info "  Budget: $total / $overall_budget (${pct}%)"
            fi
        fi
    fi

    echo ""
    read -rp "Press Enter to go back..."
}

detailed_reports() {
    while true; do
        clear
        gum style --border rounded --padding "1 2" "Detailed Reports"
        echo ""

        choice=$(gum choose "Category Breakdown" "Month-to-Month Comparison" "Yearly Summary" "Back")

        case "$choice" in
            "Category Breakdown")
                category_breakdown
                ;;
            "Month-to-Month Comparison")
                monthly_trends
                ;;
            "Yearly Summary")
                yearly_summary
                ;;
            "Back")
                break
                ;;
        esac
    done
}

category_breakdown() {
    clear
    gum style --border rounded --padding "1 2" "Category Breakdown"
    echo ""

    read -rp "Year (leave blank for all time): " yr
    yr=$(echo "$yr" | tr -d "'\"")

    local where_add=""
    local title="All Time"
    if [[ -n "$yr" && "$yr" =~ ^[0-9]{4}$ ]]; then
        where_add="AND strftime('%Y', e.date) = '$yr'"
        title="Year $yr"
    fi

    local total_all
    total_all=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM expenses e
        WHERE e.user_id = $CURRENT_USER_ID $where_add;")

    info "=== Category Breakdown — $title (Total: $total_all) ==="
    echo ""
    printf "  %-22s %10s  %6s  %s\n" "Category" "Amount" "%" "Bar"
    printf "  %s\n" "$(printf '%.0s-' {1..65})"

    while IFS='|' read -r cat amount; do
        local pct bar_len bar
        if (( $(echo "$total_all > 0" | bc -l 2>/dev/null || echo 0) )); then
            pct=$(echo "scale=1; $amount * 100 / $total_all" | bc 2>/dev/null || echo "0")
            bar_len=$(echo "scale=0; $pct / 5" | bc 2>/dev/null || echo "0")
            bar_len=$(( bar_len > 0 ? bar_len : 0 ))
            bar=$(printf '%0.s#' $(seq 1 $bar_len 2>/dev/null))
        else
            pct="0.0"
            bar=""
        fi
        printf "  %-22s %10.2f  %5.1f%%  %s\n" "$cat" "$amount" "$pct" "$bar"
    done < <(sqlite3 "$db" "SELECT COALESCE(c.name,'Uncategorized'), ROUND(SUM(e.amount),2)
        FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
        WHERE e.user_id = $CURRENT_USER_ID $where_add
        GROUP BY c.name ORDER BY SUM(e.amount) DESC;")

    echo ""
    printf "  %-22s %10.2f\n" "TOTAL" "$total_all"
    echo ""
    read -rp "Press Enter to go back..."
}

monthly_trends() {
    clear
    gum style --border rounded --padding "1 2" "Month-to-Month Comparison (Last 12 Months)"
    echo ""

    printf "  %-10s %12s  %s\n" "Month" "Amount" "Trend"
    printf "  %s\n" "$(printf '%.0s-' {1..50})"

    local prev_amount=0
    while IFS='|' read -r month amount; do
        local trend=""
        if (( $(echo "$prev_amount > 0" | bc -l 2>/dev/null || echo 0) )); then
            if (( $(echo "$amount > $prev_amount" | bc -l 2>/dev/null || echo 0) )); then
                trend="▲"
            elif (( $(echo "$amount < $prev_amount" | bc -l 2>/dev/null || echo 0) )); then
                trend="▼"
            else
                trend="─"
            fi
        fi
        printf "  %-10s %12.2f  %s\n" "$month" "$amount" "$trend"
        prev_amount="$amount"
    done < <(sqlite3 "$db" "SELECT strftime('%Y-%m', date), ROUND(SUM(amount),2)
        FROM expenses WHERE user_id = $CURRENT_USER_ID
        AND date >= date('now', '-12 months')
        GROUP BY strftime('%Y-%m', date) ORDER BY strftime('%Y-%m', date) ASC;")

    echo ""
    read -rp "Press Enter to go back..."
}

yearly_summary() {
    clear
    gum style --border rounded --padding "1 2" "Yearly Summary"
    echo ""

    printf "  %-6s %14s  %12s  %10s\n" "Year" "Total Spent" "Avg/Month" "Entries"
    printf "  %s\n" "$(printf '%.0s-' {1..50})"

    while IFS='|' read -r yr total months count; do
        local avg
        avg=$(echo "scale=2; $total / $months" | bc 2>/dev/null || echo "0")
        printf "  %-6s %14.2f  %12.2f  %10s\n" "$yr" "$total" "$avg" "$count"
    done < <(sqlite3 "$db" "SELECT strftime('%Y', date), ROUND(SUM(amount),2),
            COUNT(DISTINCT strftime('%Y-%m', date)), COUNT(*)
        FROM expenses WHERE user_id = $CURRENT_USER_ID
        GROUP BY strftime('%Y', date) ORDER BY strftime('%Y', date) DESC;")

    echo ""
    read -rp "Press Enter to go back..."
}
