# Protocol Buffers - Google's data interchange format
# Copyright 2026 Google LLC
#
# Use of this source code is governed by a BSD-style
# license that can be found in the LICENSE file or at
# https://developers.google.com/open-source/licenses/bsd
"""Tests for the protoc_authenticity rule."""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("//:protobuf_version.bzl", "PROTOC_VERSION")
load("//bazel/common:proto_common.bzl", "proto_common")

_AUTHENTICITY_VALIDATION = "//bazel/private/oss/toolchains/prebuilt:authenticity_validation"
_ALLOW_NONSTANDARD_PROTOC = str(Label("//bazel/flags:allow_nonstandard_protoc"))

def protoc_authenticity_test_suite(name):
    tests = [_test_nonstandard_protoc_is_not_checked]

    # Without toolchain resolution, no other protoc can be registered.
    if proto_common.INCOMPATIBLE_ENABLE_PROTO_TOOLCHAIN_RESOLUTION:
        tests.append(_test_protoc_checks_its_version)
    test_suite(
        name = name,
        tests = tests,
    )

def _test_nonstandard_protoc_is_not_checked(name):
    analysis_test(
        name = name,
        target = _AUTHENTICITY_VALIDATION,
        impl = _test_nonstandard_protoc_is_not_checked_impl,
        config_settings = {_ALLOW_NONSTANDARD_PROTOC: True},
    )

def _test_nonstandard_protoc_is_not_checked_impl(env, target):
    env.expect.that_target(target).output_group("_validation").contains_exactly([])

def _test_protoc_checks_its_version(name):
    analysis_test(
        name = name,
        target = _AUTHENTICITY_VALIDATION,
        impl = _test_protoc_checks_its_version_impl,
        config_settings = {_ALLOW_NONSTANDARD_PROTOC: False},
    )

def _test_protoc_checks_its_version_impl(env, target):
    output = "{package}/{name}.binpb"
    env.expect.that_target(target).output_group("_validation").contains_exactly([output])

    env.expect.that_target(target).action_generating(output).argv().contains(
        "--require_version=" + PROTOC_VERSION.replace("-rc-", "-rc"),
    )
