#!/bin/bash

source ./providers/database.sh

db=$database

getUserInfo() {
    read -p "Enter your username: " username
    read -s -p "Enter your password: " password
    echo
}

getUserInfo

checkCredentials() {
    result=$(sqlite3 "$db" "Select id, first_name, user_type from users where username='$username' and password='$password';")
    if [[ -n "$result" ]]; then
        CURRENT_USER_ID=$(echo "$result" | cut -d'|' -f1)
        CURRENT_FIRST_NAME=$(echo "$result" | cut -d'|' -f2)
        CURRENT_USER_TYPE=$(echo "$result" | cut -d'|' -f3)
        CURRENT_USERNAME="$username"
        success "Login successful! Welcome back, $CURRENT_FIRST_NAME. (${CURRENT_USER_TYPE^} account)"
        source pages/dashboard.sh
    else
        error "Invalid username or password. Please try again."
        source pages/auth.sh
    fi
}

checkCredentials
