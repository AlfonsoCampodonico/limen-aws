# limen-aws

The AWS SDK for [Limen](https://limen-lang.org).

[![ci](https://github.com/AlfonsoCampodonico/limen-aws/actions/workflows/ci.yml/badge.svg)](https://github.com/AlfonsoCampodonico/limen-aws/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

It has S3, SQS, SES, DynamoDB, Secrets Manager and STS. It is young: it was
tried with MinIO and moto, which stand in for AWS, and not yet with AWS itself.

## Start

You need [Limen](https://limen-lang.org) 0.9.19 or later:

```
curl -fsSL https://limen-lang.org/install | sh
```

Make a folder with two files. `limen.toml` says what the program is made of
and what it may reach:

```toml
[package]
name = "files"

[dependencies]
aws = { git = "https://github.com/AlfonsoCampodonico/limen-aws.git", commit = "COMMIT", caps = ["net", "fs", "env", "clock", "rand"] }

[grants]
net = ["my-files.s3.eu-west-1.amazonaws.com:443"]
env = ["AWS_REGION", "AWS_ACCESS_KEY_ID", "AWS_SECRET_ACCESS_KEY", "AWS_SESSION_TOKEN"]
```

For `COMMIT` take the newest [commit](https://github.com/AlfonsoCampodonico/limen-aws/commits/main),
all 40 characters of it. `my-files` is the name of your bucket, here and in
`main.lmn`:

```
use aws
use aws/s3

fn main(root: Root) -> Result[(), dyn Error] {
    let c = aws.from_env(root.net, root.fs, root.env, root.clock, root.rand)?
    s3.put_object(c, "my-files", "a.txt", "Hello".to_bytes(), content_type: Some("text/plain"))?
    match s3.get_object(c, "my-files", "b.txt") {
        Ok(o) => root.stdout.print("{o.body.len()} bytes"),
        Err(aws.Refused(r)) if r.code == "NoSuchKey" => root.stdout.print("not there"),
        Err(e) => { return Err(e) },
    }
    Ok(())
}
```

Then, with keys that may read and write that bucket:

```
export AWS_REGION=eu-west-1 AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=...
limen run main.lmn
```

It prints `not there`, and `a.txt` is in the bucket. (Keys that may not list
the bucket get `AccessDenied` for a file that is not there.)

A program reaches only the hosts it is granted, whatever its keys would let it
do.

### Without an account

[MinIO](https://min.io) speaks the protocol of S3. With one on your machine
that has the bucket `my-files`, put `"127.0.0.1:9000"` in `net` and
`"AWS_ENDPOINT_URL"` in `env`, and set `AWS_ENDPOINT_URL=http://127.0.0.1:9000`
beside MinIO's own keys.

### On EKS

A role needs no keys in the program. For one that comes with the service
account (IRSA), the grants are:

```toml
[grants]
net = ["my-files.s3.eu-west-1.amazonaws.com:443", "sts.eu-west-1.amazonaws.com:443"]
env = ["AWS_REGION", "AWS_ROLE_ARN", "AWS_WEB_IDENTITY_TOKEN_FILE"]
fs = "/var/run/secrets/eks.amazonaws.com/serviceaccount:ro"
```

## Services

`aws/s3`, `aws/sqs`, `aws/ses` (version 2), `aws/dynamodb`, `aws/secretsmanager` and `aws/sts`. A program has only those it uses.

A function has the name of the operation, with what is required first and the rest by name. A value AWS calls sensitive is a `secret.Secret`, which does not print. A structure has a function that makes it, so that you give only what you need: `s3.tag("team", "web")`. `gen.lmn` writes these modules from the definitions that AWS publishes, comments included; for one more service, put its model in `models` and add a line to `gen.sh`.

Left out: operations that stream events (S3's SelectObjectContent), and those whose host begins with something of the account. Each module says at its top what it lacks. A body is in memory, whole: large files go up in parts (`s3.upload_part`), or straight from the browser with `s3.put_object_link`.

## Where the keys come from

`aws.from_env` takes the first of these that is there:

| Variables | What it is |
| --- | --- |
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | keys |
| `AWS_ROLE_ARN`, `AWS_WEB_IDENTITY_TOKEN_FILE` | a role of a service account on EKS (IRSA) |
| `AWS_CONTAINER_CREDENTIALS_FULL_URI`, `AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE` | Pod Identity on EKS, and ECS |

EKS sets the last two rows by itself. `fs` is the directory of the token: `/var/run/secrets/eks.amazonaws.com/serviceaccount` for IRSA, and `/var/run/secrets/pods.eks.amazonaws.com/serviceaccount` for Pod Identity, whose agent is at `169.254.170.23:80`. Keys that end are asked for again five minutes before they do.

The region is `AWS_REGION`, and `AWS_ENDPOINT_URL` is another server, such as MinIO. `aws.client(net, clock, rand, region, aws.keys(id, secret))` takes all of it by hand.

The metadata service of EC2 and the files in `~/.aws` are not read.

## Errors

A function gives an `aws.Failure`: `aws.Refused` when the service answered, with its `code` and `request_id`, or an `IoError`. A request is tried up to three times when the service is busy or cannot be reached (`tries` and `lasts` of the client).

## Tests

`limen test aws.lmn` holds the signatures to those of Amazon's own library. `servers.lmn` runs the services against MinIO and moto; the top of it says how.

## License

MIT: see [LICENSE](LICENSE). The modules of the services are written from the
API models of AWS, comments included, which are under the Apache License 2.0:
see [NOTICE](NOTICE). This project is not affiliated with Amazon.
