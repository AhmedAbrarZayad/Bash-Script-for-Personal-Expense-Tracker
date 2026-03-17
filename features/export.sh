#!/bin/bash

export_data() {
    clear
    gum style --border rounded --padding "1 2" "Export Data"
    echo ""

    format=$(gum choose "Export as CSV" "Export as Plain Text" "Cancel")
    [[ "$format" == "Cancel" ]] && return

    local default_file
    default_file="expenses_${CURRENT_USERNAME}_$(date +%Y%m%d)"

    if [[ "$format" == "Export as CSV" ]]; then
        default_file="${default_file}.csv"
    else
        default_file="${default_file}.txt"
    fi

    read -rp "Output filename [$default_file]: " outfile
    outfile="${outfile:-$default_file}"
    outfile=$(echo "$outfile" | tr -d "'\"")

    if [[ "$format" == "Export as CSV" ]]; then
        _export_csv "$outfile"
    else
        _export_text "$outfile"
    fi
}

_export_csv() {
    local outfile="$1"

    {
        echo "ID,Date,Category,Amount,Description"
        sqlite3 "$db" "SELECT e.id, e.date, COALESCE(c.name,'Uncategorized'), e.amount, COALESCE(e.description,'')
            FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
            WHERE e.user_id = $CURRENT_USER_ID ORDER BY e.date DESC;" | while IFS='|' read -r id date cat amount desc; do
            # Wrap description in quotes to handle commas
            echo "$id,$date,$cat,$amount,\"$desc\""
        done
    } > "$outfile"

    if [[ $? -eq 0 ]]; then
        local count
        count=$(sqlite3 "$db" "SELECT COUNT(*) FROM expenses WHERE user_id = $CURRENT_USER_ID;")
        success "Exported $count expenses to '$outfile'."
    else
        error "Export failed."
    fi

    read -rp "Press Enter to continue..."
}

_export_text() {
    local outfile="$1"
    local cur_month_str cur_year
    cur_month_str=$(date +%m)
    cur_year=$(date +%Y)

    {
        echo "Personal Expense Tracker — Export"
        echo "User: $CURRENT_FIRST_NAME ($CURRENT_USERNAME)"
        echo "Exported: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "$(printf '%.0s=' {1..60})"
        echo ""

        echo "ALL EXPENSES"
        echo "$(printf '%.0s-' {1..60})"
        printf "%-5s %-12s %-15s %10s  %-30s\n" "ID" "Date" "Category" "Amount" "Description"
        printf "%-5s %-12s %-15s %10s  %-30s\n" "-----" "------------" "---------------" "----------" "------------------------------"
        sqlite3 "$db" "SELECT e.id, e.date, COALESCE(c.name,'Uncategorized'), e.amount, COALESCE(e.description,'')
            FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
            WHERE e.user_id = $CURRENT_USER_ID ORDER BY e.date DESC;" | while IFS='|' read -r id date cat amount desc; do
            printf "%-5s %-12s %-15s %10.2f  %-30s\n" "$id" "$date" "$cat" "$amount" "$desc"
        done

        local total
        total=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM expenses WHERE user_id = $CURRENT_USER_ID;")
        echo "$(printf '%.0s-' {1..60})"
        printf "%-34s %10.2f\n" "TOTAL ALL TIME:" "$total"
        echo ""

        echo "MONTHLY SUMMARY ($(date +%B) $cur_year)"
        echo "$(printf '%.0s-' {1..40})"
        sqlite3 "$db" "SELECT COALESCE(c.name,'Uncategorized'), ROUND(SUM(e.amount),2)
            FROM expenses e LEFT JOIN categories c ON e.category_id = c.id
            WHERE e.user_id = $CURRENT_USER_ID
            AND strftime('%m', e.date) = '$cur_month_str'
            AND strftime('%Y', e.date) = '$cur_year'
            GROUP BY c.name ORDER BY SUM(e.amount) DESC;" | while IFS='|' read -r cat amount; do
            printf "  %-20s %10.2f\n" "$cat" "$amount"
        done

        local month_total
        month_total=$(sqlite3 "$db" "SELECT COALESCE(ROUND(SUM(amount),2),0) FROM expenses
            WHERE user_id = $CURRENT_USER_ID
            AND strftime('%m', date) = '$cur_month_str'
            AND strftime('%Y', date) = '$cur_year';")
        printf "  %-20s %10.2f\n" "TOTAL THIS MONTH:" "$month_total"

    } > "$outfile"

    if [[ $? -eq 0 ]]; then
        success "Data exported to '$outfile'."
    else
        error "Export failed."
    fi

    read -rp "Press Enter to continue..."
}
