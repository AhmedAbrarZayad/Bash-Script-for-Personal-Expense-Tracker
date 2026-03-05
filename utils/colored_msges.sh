#!/bin/bash

source config.sh


welcome() {
    printf "${YELLOW}$1${NC}\n"
}

success() {
    printf "${GREEN}$1${NC}\n"
}

info() {
    printf "${BLUE}$1${NC}\n"
}

error() {
    printf "${RED}$1${NC}\n"
}