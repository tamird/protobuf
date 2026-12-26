# Protocol Buffers - Google's data interchange format
# Copyright 2026 Google LLC
#
# Use of this source code is governed by a BSD-style
# license that can be found in the LICENSE file or at
# https://developers.google.com/open-source/licenses/bsd
"""Tests for the protoc_authenticity rule."""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("//bazel/common:proto_common.bzl", "proto_common")
load("//bazel/toolchains:proto_toolchain.bzl", "proto_toolchain")

_AUTHENTICITY_VALIDATION = "//bazel/private/oss/toolchains/prebuilt:authenticity_validation"
_PREFER_PREBUILT_PROTOC = str(Label("//bazel/flags:prefer_prebuilt_protoc"))

def protoc_authenticity_test_suite(name):
    tests = [_test_protoc_from_source_is_not_checked]

    # Without toolchain resolution, no other protoc can be registered.
    if proto_common.INCOMPATIBLE_ENABLE_PROTO_TOOLCHAIN_RESOLUTION:
        tests.append(_test_protoc_from_other_repository_is_checked)
    test_suite(
        name = name,
        tests = tests,
    )

def _test_protoc_from_source_is_not_checked(name):
    analysis_test(
        name = name,
        target = _AUTHENTICITY_VALIDATION,
        impl = _test_protoc_from_source_is_not_checked_impl,
        config_settings = {_PREFER_PREBUILT_PROTOC: False},
    )

def _test_protoc_from_source_is_not_checked_impl(env, target):
    env.expect.that_target(target).output_group("_validation").contains_exactly([])

def _test_protoc_from_other_repository_is_checked(name):
    # Any executable file of another repository will do: the test only analyzes
    # the action.
    proto_toolchain(
        name = name + "_protoc",
        proto_compiler = "@bazel_tools//tools/test:test_setup",
    )
    analysis_test(
        name = name,
        target = _AUTHENTICITY_VALIDATION,
        impl = _test_protoc_from_other_repository_is_checked_impl,
        config_settings = {
            "//command_line_option:extra_toolchains": [
                str(native.package_relative_label(name + "_protoc_toolchain")),
            ],
        },
    )

def _test_protoc_from_other_repository_is_checked_impl(env, target):
    env.expect.that_target(target).output_group("_validation").contains_exactly([
        "{package}/validation_output.txt",
    ])
