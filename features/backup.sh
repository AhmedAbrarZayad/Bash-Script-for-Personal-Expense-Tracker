#!/bin/bash

backup_restore() {
    while true; do
        clear
        gum style --border rounded --padding "1 2" "Backup & Restore"
        echo ""

        choice=$(gum choose "Backup Data" "Restore from Backup" "List Backups" "Back")

        case "$choice" in
            "Backup Data")
                backup_data
                ;;
            "Restore from Backup")
                restore_data
                ;;
            "List Backups")
                list_backups
                ;;
            "Back")
                break
                ;;
        esac
    done
}

backup_data() {
    clear
    gum style --border rounded --padding "1 2" "Backup Data"
    echo ""

    local backup_dir="data/backups"
    mkdir -p "$backup_dir"

    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_file="${backup_dir}/backup_${CURRENT_USERNAME}_${timestamp}.db"

    cp "$db" "$backup_file"

    if [[ $? -eq 0 ]]; then
        success "Backup saved to '$backup_file'."
        local size
        size=$(du -h "$backup_file" 2>/dev/null | cut -f1)
        info "  File size: $size"
    else
        error "Backup failed."
    fi

    echo ""
    read -rp "Press Enter to continue..."
}

list_backups() {
    clear
    gum style --border rounded --padding "1 2" "Available Backups"
    echo ""

    local backup_dir="data/backups"

    if [[ ! -d "$backup_dir" ]]; then
        info "No backups found."
        read -rp "Press Enter to go back..."
        return
    fi

    local count
    count=$(ls "$backup_dir"/backup_*.db 2>/dev/null | wc -l)

    if [[ "$count" -eq 0 ]]; then
        info "No backups found. Use 'Backup Data' to create one."
        echo ""
        read -rp "Press Enter to go back..."
        return
    fi

    info "$count backup(s) found:"
    echo ""
    printf "  %-50s %10s\n" "File" "Size"
    printf "  %s\n" "$(printf '%.0s-' {1..62})"

    ls -1t "$backup_dir"/backup_*.db 2>/dev/null | while read -r f; do
        local size
        size=$(du -h "$f" 2>/dev/null | cut -f1)
        printf "  %-50s %10s\n" "$(basename "$f")" "$size"
    done

    echo ""
    read -rp "Press Enter to go back..."
}

restore_data() {
    clear
    gum style --border rounded --padding "1 2" "Restore from Backup"
    echo ""

    local backup_dir="data/backups"

    if [[ ! -d "$backup_dir" ]]; then
        info "No backups found."
        read -rp "Press Enter to go back..."
        return
    fi

    local backup_files=()
    while IFS= read -r f; do
        backup_files+=("$(basename "$f")")
    done < <(ls -1t "$backup_dir"/backup_*.db 2>/dev/null)

    if [[ ${#backup_files[@]} -eq 0 ]]; then
        info "No backups found."
        read -rp "Press Enter to go back..."
        return
    fi

    backup_files+=("Cancel")
    selected=$(gum choose "${backup_files[@]}")
    [[ "$selected" == "Cancel" ]] && return

    echo ""
    info "WARNING: This will replace your current database with the selected backup."
    info "All data created after the backup date will be lost."
    echo ""
    read -rp "Type 'yes' to confirm restore: " confirm

    if [[ "$confirm" != "yes" ]]; then
        info "Restore cancelled."
        read -rp "Press Enter to go back..."
        return
    fi

    # Backup current state before restoring
    local auto_backup="data/backups/pre_restore_$(date +%Y%m%d_%H%M%S).db"
    cp "$db" "$auto_backup"
    info "  Current data backed up to: $(basename "$auto_backup")"

    cp "${backup_dir}/${selected}" "$db"

    if [[ $? -eq 0 ]]; then
        success "Data restored from '$selected'."
        info "Please log in again to reload your data."
        exit 0
    else
        error "Restore failed. Your previous data is safe."
    fi

    read -rp "Press Enter to continue..."
}
