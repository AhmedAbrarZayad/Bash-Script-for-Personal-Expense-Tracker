#!/bin/bash


source utils/colored_msges.sh


read -p "Are you a new user? (y/n): " is_new_user

if [[ "$is_new_user" == "y" ]]; then
    source pages/signup.sh
else
    source pages/signin.sh
fi
