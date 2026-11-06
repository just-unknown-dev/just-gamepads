#include "evdev_layout.h"

#include <gtest/gtest.h>

#include <set>

namespace just_gamepads {
namespace test {

TEST(ButtonIndexFor, MapsTheStandardButtonsInW3COrder) {
  EXPECT_EQ(ButtonIndexFor(BTN_SOUTH, false), 0);
  EXPECT_EQ(ButtonIndexFor(BTN_EAST, false), 1);
  EXPECT_EQ(ButtonIndexFor(BTN_TL, false), 4);
  EXPECT_EQ(ButtonIndexFor(BTN_TR, false), 5);
  EXPECT_EQ(ButtonIndexFor(BTN_TL2, false), 6);
  EXPECT_EQ(ButtonIndexFor(BTN_TR2, false), 7);
  EXPECT_EQ(ButtonIndexFor(BTN_SELECT, false), 8);
  EXPECT_EQ(ButtonIndexFor(BTN_START, false), 9);
  EXPECT_EQ(ButtonIndexFor(BTN_THUMBL, false), 10);
  EXPECT_EQ(ButtonIndexFor(BTN_THUMBR, false), 11);
  EXPECT_EQ(ButtonIndexFor(BTN_DPAD_UP, false), 12);
  EXPECT_EQ(ButtonIndexFor(BTN_DPAD_DOWN, false), 13);
  EXPECT_EQ(ButtonIndexFor(BTN_DPAD_LEFT, false), 14);
  EXPECT_EQ(ButtonIndexFor(BTN_DPAD_RIGHT, false), 15);
}

TEST(ButtonIndexFor, XboxDriversReportFaceButtonsByLetter) {
  // xpad: BTN_X (== BTN_NORTH) is the Xbox X button, on the left.
  EXPECT_EQ(ButtonIndexFor(BTN_X, false), 2);
  EXPECT_EQ(ButtonIndexFor(BTN_Y, false), 3);
}

TEST(ButtonIndexFor, SonyAndNintendoReportFaceButtonsByPosition) {
  ASSERT_TRUE(UsesPositionalFaceButtons(kSonyVendorId));
  ASSERT_TRUE(UsesPositionalFaceButtons(kNintendoVendorId));
  EXPECT_FALSE(UsesPositionalFaceButtons(0x045E));  // Microsoft
  EXPECT_EQ(ButtonIndexFor(BTN_NORTH, true), 3);  // Triangle: top
  EXPECT_EQ(ButtonIndexFor(BTN_WEST, true), 2);   // Square: left
  EXPECT_EQ(ButtonIndexFor(BTN_SOUTH, true), 0);  // Cross: bottom
}

TEST(ButtonIndexFor, EveryIndexIsReachedOnceAndOthersAreIgnored) {
  for (bool positional : {false, true}) {
    std::set<int> seen;
    for (int code = 0; code <= KEY_MAX; code++) {
      const int index = ButtonIndexFor(code, positional);
      if (index < 0) continue;
      EXPECT_LT(index, 16);
      EXPECT_TRUE(seen.insert(index).second) << "index " << index << " twice";
    }
    EXPECT_EQ(seen.size(), 16u);
  }
  EXPECT_EQ(ButtonIndexFor(BTN_MODE, false), -1);  // the guide button
  EXPECT_EQ(ButtonIndexFor(KEY_A, false), -1);
}

TEST(Normalize, MapsTheDeviceRangeOntoSticksAndTriggers) {
  EXPECT_DOUBLE_EQ(Normalize(-32768, -32768, 32767, true), -1.0);
  EXPECT_DOUBLE_EQ(Normalize(32767, -32768, 32767, true), 1.0);
  EXPECT_DOUBLE_EQ(Normalize(0, 0, 255, false), 0.0);
  EXPECT_DOUBLE_EQ(Normalize(255, 0, 255, false), 1.0);
  EXPECT_NEAR(Normalize(128, 0, 256, true), 0.0, 1e-12);
}

TEST(Normalize, ClampsOutOfRangeValuesAndEmptyRanges) {
  EXPECT_DOUBLE_EQ(Normalize(300, 0, 255, false), 1.0);
  EXPECT_DOUBLE_EQ(Normalize(-5, 0, 255, false), 0.0);
  EXPECT_DOUBLE_EQ(Normalize(7, 4, 4, true), 0.0);
}

TEST(ChooseStickTriggerCodes, XpadAndPlayStationUseRxRyAndZRz) {
  const std::set<int> axes = {ABS_X, ABS_Y, ABS_RX, ABS_RY, ABS_Z, ABS_RZ};
  const StickTriggerCodes codes =
      ChooseStickTriggerCodes([&](int code) { return axes.count(code) > 0; });
  EXPECT_EQ(codes.left_x, ABS_X);
  EXPECT_EQ(codes.left_y, ABS_Y);
  EXPECT_EQ(codes.right_x, ABS_RX);
  EXPECT_EQ(codes.right_y, ABS_RY);
  EXPECT_EQ(codes.left_trigger, ABS_Z);
  EXPECT_EQ(codes.right_trigger, ABS_RZ);
}

TEST(ChooseStickTriggerCodes, XboxOverBluetoothUsesZRzAndBrakeGas) {
  const std::set<int> axes = {ABS_X, ABS_Y, ABS_Z, ABS_RZ, ABS_BRAKE,
                              ABS_GAS};
  const StickTriggerCodes codes =
      ChooseStickTriggerCodes([&](int code) { return axes.count(code) > 0; });
  EXPECT_EQ(codes.right_x, ABS_Z);
  EXPECT_EQ(codes.right_y, ABS_RZ);
  EXPECT_EQ(codes.left_trigger, ABS_BRAKE);
  EXPECT_EQ(codes.right_trigger, ABS_GAS);
}

TEST(ChooseStickTriggerCodes, MissingAxesStayAbsent) {
  const StickTriggerCodes codes =
      ChooseStickTriggerCodes([](int code) { return code == ABS_X; });
  EXPECT_EQ(codes.left_x, ABS_X);
  EXPECT_EQ(codes.left_y, -1);
  EXPECT_EQ(codes.right_x, -1);
  EXPECT_EQ(codes.right_y, -1);
  EXPECT_EQ(codes.left_trigger, -1);
  EXPECT_EQ(codes.right_trigger, -1);
}

}  // namespace test
}  // namespace just_gamepads
