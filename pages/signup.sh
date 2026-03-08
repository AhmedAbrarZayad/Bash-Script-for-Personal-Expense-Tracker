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
}

getUserInfo

InsertCredentials() {
    sqlite3 "$db" "INSERT INTO users (first_name, last_name, username, password) VALUES ('$first_name', '$last_name', '$username', '$password');"
    result=$(sqlite3 "$db" "Select * from users where username='$username' and password='$password';")
    if [[ -n "$result" ]]; then
        success "Signup successful! Welcome, $first_name."
        source pages/dashboard.sh
    else
        error "Signup failed. Please try again."
        source pages/auth.sh
    fi
}

InsertCredentials
