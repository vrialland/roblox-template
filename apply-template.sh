#!/bin/sh

# Ask user for owner name
echo "Enter the owner name (e.g., John Doe):"
read OWNER_NAME
# Ask user for project name
echo "Enter the project name (e.g., MyProject):"
read PROJECT_NAME
# Replace in all files of the folder and subfolders toto with PROJECT_NAME and bob with OWNER_NAME
LC_CTYPE=C find . -type f -exec sed -i '' -e "s/{{project}}/$PROJECT_NAME/g" -e "s/{{owner}}/$OWNER_NAME/g" {} +
