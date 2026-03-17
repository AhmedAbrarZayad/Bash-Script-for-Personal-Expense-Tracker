#/bin/bash

#!/bin/bash


source ./providers/database.sh
db=$database

getUserInfo() {
    read -p "Enter your first name: " first_name
    read -p "Enter your last name: " last_name
    read -p "Enter your username: " username
    read -s -p "Enter your password: " password
    echo
    echo ""
    info "Select account type:"
    user_type=$(gum choose "free" "premium")
}

getUserInfo

InsertCredentials() {
    sqlite3 "$db" "INSERT INTO users (first_name, last_name, username, password, user_type) VALUES ('$first_name', '$last_name', '$username', '$password', '$user_type');"
    result=$(sqlite3 "$db" "Select id, first_name, user_type from users where username='$username' and password='$password';")
    if [[ -n "$result" ]]; then
        CURRENT_USER_ID=$(echo "$result" | cut -d'|' -f1)
        CURRENT_FIRST_NAME=$(echo "$result" | cut -d'|' -f2)
        CURRENT_USER_TYPE=$(echo "$result" | cut -d'|' -f3)
        CURRENT_USERNAME="$username"
        success "Signup successful! Welcome, $first_name. (${user_type^} account)"
        source pages/dashboard.sh
    else
        error "Signup failed. Please try again."
        source pages/auth.sh
    fi
}

InsertCredentials
