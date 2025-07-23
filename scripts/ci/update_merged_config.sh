#!/usr/bin/env bash
set -e

if git diff --stat --exit-code; then
	echo "nothing changed - finished!"
	exit 0
fi
if [ -z "$GITLAB_TOKEN" ]; then
	echo "no variable GITLAB_TOKEN available to push automatically!"
	echo "Please update the cip_merged_configs manually"
	exit 1
fi

echo "update branch $CI_COMMIT_REF_NAME"
git config user.email "$CI_BOT_EMAIL"
git config user.name "$CI_BOT_USER"
git checkout "$CI_COMMIT_REF_NAME"
git add	./*cip_merged_defconfig
git commit -m "[CI] Update cip_merged_config"

if  ! git push "https://oauth2:${GITLAB_TOKEN}@${CI_SERVER_HOST}/${CI_PROJECT_PATH}.git" -o ci.skip; then
	echo "could not push to ${CI_SERVER_HOST}/${CI_PROJECT_PATH} with token!"
	exit 1
fi

