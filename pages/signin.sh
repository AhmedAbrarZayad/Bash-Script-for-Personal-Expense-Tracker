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
    result=$(sqlite3 "$db" "Select * from users where username='$username' and password='$password';")
    if [[ -n "$result" ]]; then
        success "Login successful! Welcome back, $username."
        source pages/dashboard.sh
    else
        error "Invalid username or password. Please try again."
        source pages/auth.sh
    fi
}

checkCredentials
