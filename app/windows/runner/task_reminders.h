#ifndef RUNNER_TASK_REMINDERS_H_
#define RUNNER_TASK_REMINDERS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <memory>

void SetTaskReminderAppId();

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
RegisterTaskReminders(flutter::BinaryMessenger* messenger);

#endif
