#!/bin/bash

source ./utils/colored_msges.sh

while true; do
    clear
    # Header
    gum style --border rounded --padding "1 2" "Expense Tracker Dashboard"

    # Interactive selection
    choice=$(gum choose \
        "Add Expense" \
        "View Report" \
        "Manage Categories" \
        "Update Profile" \
        "Logout")

    # Handle selection
    case "$choice" in
        "Add Expense")
            info "Add expense selected"
            # call your add expense function here
            ;;
        "View Report")
            info "View report selected"
            # call your view report function here
            ;;
        "Manage Categories")
            info "Manage categories selected"
            # call your manage categories function here
            ;;
        "Update Profile")
            info "Update profile selected"
            # call your update profile function here
            ;;
        "Logout")
            success "Logging out..."
            break
            ;;
        *)
            error "Invalid choice, try again!"
            ;;
    esac

    # Wait for user to press Enter before showing menu again
    read -rp "Press Enter to continue..."
done