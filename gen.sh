#!/bin/sh
# Writes the modules of the services again, from the models in `models`:
# https://github.com/aws/api-models-aws, commit 60e5ceb684d7 of 2026-10-14.
set -e
LIMEN=${LIMEN:-limen}
one() {
    $LIMEN run gen.lmn --grant fs=models:ro -- "$1.json" $3 $4 > "$2.lmn.new"
    mv "$2.lmn.new" "$2.lmn"
    $LIMEN fmt --write "$2.lmn"
}
one s3 s3 --link GetObject,PutObject
one sqs sqs
one sts sts
one secrets-manager secretsmanager
one dynamodb dynamodb
one sesv2 ses
