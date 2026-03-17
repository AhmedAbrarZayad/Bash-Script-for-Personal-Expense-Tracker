#!/bin/bash

# Returns "id|name" rows for categories available to the current user
get_user_categories() {
    if [[ "$CURRENT_USER_TYPE" == "free" ]]; then
        sqlite3 "$db" "SELECT id, name FROM categories
            WHERE user_id IS NULL
            AND name IN ('Food','Transport','Bills','Shopping','Other')
            ORDER BY name;"
    else
        sqlite3 "$db" "SELECT id, name FROM categories
            WHERE user_id IS NULL OR user_id = $CURRENT_USER_ID
            ORDER BY name;"
    fi
}

manage_categories() {
    while true; do
        clear
        gum style --border rounded --padding "1 2" "Manage Categories"
        echo ""

        if [[ "$CURRENT_USER_TYPE" == "premium" ]]; then
            choice=$(gum choose "View All Categories" "Add Custom Category" "Delete Custom Category" "Back")
        else
            choice=$(gum choose "View Categories" "Back")
        fi

        case "$choice" in
            "View All Categories"|"View Categories")
                view_categories
                ;;
            "Add Custom Category")
                add_custom_category
                ;;
            "Delete Custom Category")
                delete_custom_category
                ;;
            "Back")
                break
                ;;
        esac
    done
}

view_categories() {
    clear
    gum style --border rounded --padding "1 2" "Expense Categories"
    echo ""

    if [[ "$CURRENT_USER_TYPE" == "free" ]]; then
        info "Available categories (Free plan — 5 categories):"
        echo ""
        sqlite3 "$db" "SELECT name FROM categories
            WHERE user_id IS NULL AND name IN ('Food','Transport','Bills','Shopping','Other')
            ORDER BY name;" | while read -r cat; do
            echo "  - $cat"
        done
        echo ""
        info "Upgrade to premium for custom categories and more."
    else
        info "Default categories:"
        echo ""
        sqlite3 "$db" "SELECT name FROM categories WHERE user_id IS NULL ORDER BY name;" | while read -r cat; do
            echo "  - $cat"
        done

        echo ""
        custom_count=$(sqlite3 "$db" "SELECT COUNT(*) FROM categories WHERE user_id = $CURRENT_USER_ID;")
        info "Your custom categories ($custom_count):"
        echo ""
        if [[ "$custom_count" -gt 0 ]]; then
            sqlite3 "$db" "SELECT name FROM categories WHERE user_id = $CURRENT_USER_ID ORDER BY name;" | while read -r cat; do
                echo "  - $cat"
            done
        else
            echo "  None yet. Use 'Add Custom Category' to create one."
        fi
    fi

    echo ""
    read -rp "Press Enter to go back..."
}

add_custom_category() {
    clear
    gum style --border rounded --padding "1 2" "Add Custom Category"
    echo ""

    read -rp "Category name: " cat_name
    cat_name=$(echo "$cat_name" | tr -d "'\"")

    if [[ -z "$cat_name" ]]; then
        error "Category name cannot be empty."
        read -rp "Press Enter to go back..."
        return
    fi

    exists=$(sqlite3 "$db" "SELECT COUNT(*) FROM categories
        WHERE name = '$cat_name' AND (user_id IS NULL OR user_id = $CURRENT_USER_ID);")
    if [[ "$exists" -gt 0 ]]; then
        error "Category '$cat_name' already exists."
        read -rp "Press Enter to go back..."
        return
    fi

    sqlite3 "$db" "INSERT INTO categories (user_id, name) VALUES ($CURRENT_USER_ID, '$cat_name');"
    success "Category '$cat_name' added."
    read -rp "Press Enter to continue..."
}

delete_custom_category() {
    clear
    gum style --border rounded --padding "1 2" "Delete Custom Category"
    echo ""

    custom_count=$(sqlite3 "$db" "SELECT COUNT(*) FROM categories WHERE user_id = $CURRENT_USER_ID;")
    if [[ "$custom_count" -eq 0 ]]; then
        info "You have no custom categories to delete."
        read -rp "Press Enter to go back..."
        return
    fi

    local cat_names=()
    while IFS= read -r name; do
        cat_names+=("$name")
    done < <(sqlite3 "$db" "SELECT name FROM categories WHERE user_id = $CURRENT_USER_ID ORDER BY name;")
    cat_names+=("Cancel")

    selected=$(gum choose "${cat_names[@]}")
    [[ "$selected" == "Cancel" ]] && return

    sqlite3 "$db" "DELETE FROM categories WHERE name = '$selected' AND user_id = $CURRENT_USER_ID;"
    success "Category '$selected' deleted."
    read -rp "Press Enter to continue..."
}
