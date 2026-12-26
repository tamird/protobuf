# Protocol Buffers - Google's data interchange format
# Copyright 2026 Google LLC
#
# Use of this source code is governed by a BSD-style
# license that can be found in the LICENSE file or at
# https://developers.google.com/open-source/licenses/bsd

"Validate that the protoc binary is authentic and not spoofed by a malicious actor."

load("//bazel/common:proto_common.bzl", "proto_common")
load("//bazel/private:toolchain_helpers.bzl", "toolchains")
load(":tool_integrity.bzl", "RELEASE_VERSION")

def _protoc_authenticity_impl(ctx):
    # When this flag is disabled, then users have no way to replace the protoc binary with their own toolchain registration.
    # Therefore there's no validation to perform.
    if not proto_common.INCOMPATIBLE_ENABLE_PROTO_TOOLCHAIN_RESOLUTION:
        return [OutputGroupInfo(_validation = depset())]
    if not ctx.attr.fail_on_mismatch:
        return [OutputGroupInfo(_validation = depset())]
    toolchain = ctx.toolchains[toolchains.PROTO_TOOLCHAIN]
    if not toolchain:
        fail("Protocol compiler toolchain could not be resolved.")

    # RELEASE_VERSION and protoc do not agree on "-dev": a checkout of the tag
    # v39.0 has "v39.0-dev" here and builds protoc 39.0, and update_prebuilts.sh
    # writes "v39.0" for protoc 39.0-dev. --require_version ignores it in protoc.
    # A release candidate is "-rc-1" in PROTOC_VERSION and "-rc1" in protoc.
    version = RELEASE_VERSION.removeprefix("v").removesuffix("-dev").replace("-rc-", "-rc")

    # Bazel requires an output, and protoc writes one only if it has an input.
    empty_proto = ctx.actions.declare_file(ctx.label.name + ".proto")
    ctx.actions.write(empty_proto, "syntax = \"proto3\";\n")
    validation_output = ctx.actions.declare_file(ctx.label.name + ".binpb")

    args = ctx.actions.args()
    args.add(version, format = "--require_version=%s")
    args.add(empty_proto.dirname, format = "--proto_path=%s")
    args.add(validation_output, format = "--descriptor_set_out=%s")
    args.add(empty_proto)
    ctx.actions.run(
        mnemonic = "ProtocAuthenticityCheck",
        executable = toolchain.proto.proto_compiler,
        arguments = [args],
        inputs = [empty_proto],
        outputs = [validation_output],
        toolchain = toolchains.PROTO_TOOLCHAIN,
        # Bazel starts the error with this message if the action fails. A protoc
        # that is too old to know --require_version only prints "Unknown flag",
        # so the message has to say what is wrong and what to do.
        progress_message = "Checking that protoc is version {}, the only one that this protobuf module supports (to allow others, use --{})".format(
            version,
            Label("//bazel/flags:allow_nonstandard_protoc"),
        ),
    )
    return [OutputGroupInfo(_validation = depset([validation_output]))]

protoc_authenticity = rule(
    implementation = _protoc_authenticity_impl,
    fragments = ["proto"],
    attrs = {
        "fail_on_mismatch": attr.bool(
            default = True,
            doc = "If true, the build will fail when the protoc binary does not match the expected version. If false, the version is not checked.",
        ),
    } | toolchains.if_legacy_toolchain({
        "_proto_compiler": attr.label(
            cfg = "exec",
            executable = True,
            allow_files = True,
            default = "//src/google/protobuf/compiler:protoc_minimal",
        ),
    }),
    toolchains = toolchains.use_toolchain(toolchains.PROTO_TOOLCHAIN),
)

def _fail_if_analyzed_impl(ctx):
    fail(ctx.attr.message)

fail_if_analyzed = rule(
    implementation = _fail_if_analyzed_impl,
    attrs = {
        "message": attr.string(mandatory = True),
    },
)
