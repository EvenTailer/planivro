#include "task_reminders.h"

#include <windows.h>
#include <propkey.h>
#include <propvarutil.h>
#include <shlobj.h>
#include <shobjidl.h>

#include <flutter/standard_method_codec.h>
#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.UI.Notifications.h>

#include <chrono>
#include <filesystem>
#include <map>
#include <string>

namespace {
using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
using winrt::Windows::Data::Xml::Dom::XmlDocument;
using namespace winrt::Windows::UI::Notifications;

constexpr wchar_t kToastXml[] =
    L"<visual><binding template=\"ToastGeneric\">"
    L"<text>Planivro</text><text>"
    L"\u0415\u0441\u0442\u044c \u043d\u0430\u043f\u043e\u043c\u0438\u043d\u0430\u043d\u0438\u044f "
    L"\u043e \u0437\u0430\u0434\u0430\u0447\u0430\u0445"
    L"</text></binding></visual></toast>";
constexpr GUID kToastActivator = {0x72093630, 0x4dcd, 0x4998,
                                 {0xa3, 0x25, 0x5f, 0x6c, 0x02, 0xd4, 0x71, 0x85}};

struct Identity {
  std::filesystem::path executable;
  bool installed;

  std::wstring AppId() const {
    return installed ? L"Eventailer.Planivro" : L"Eventailer.Planivro.Development";
  }
  std::wstring Protocol() const {
    return installed ? L"planivro-reminders" : L"planivro-reminders-dev";
  }
};

Identity CurrentIdentity() {
  wchar_t exe[MAX_PATH];
  const auto length = GetModuleFileNameW(nullptr, exe, ARRAYSIZE(exe));
  if (length == 0 || length >= ARRAYSIZE(exe)) winrt::throw_last_error();

  PWSTR local_app_data = nullptr;
  winrt::check_hresult(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr,
                                           &local_app_data));
  const auto installed = std::filesystem::path(local_app_data) / L"Programs" /
                         L"Planivro" / L"planivro.exe";
  CoTaskMemFree(local_app_data);
  return {exe, _wcsicmp(installed.c_str(), exe) == 0};
}

void SetProtocolString(const std::wstring& key, const wchar_t* name,
                       const std::wstring& value) {
  const auto result = RegSetKeyValueW(
      HKEY_CURRENT_USER, key.c_str(), name, REG_SZ, value.c_str(),
      static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
  winrt::check_hresult(HRESULT_FROM_WIN32(result));
}

void RegisterProtocol(const Identity& identity) {
  const auto root = L"Software\\Classes\\" + identity.Protocol();
  SetProtocolString(root, nullptr, L"URL:Planivro reminders");
  SetProtocolString(root, L"URL Protocol", L"");
  // Windows opens Planivro without forwarding the URI or any user input.
  SetProtocolString(root + L"\\shell\\open\\command", nullptr,
                    L"\"" + identity.executable.wstring() + L"\"");
}

void EnsureStartMenuIdentity(const Identity& identity) {
  const auto app_id = identity.AppId();
  PWSTR programs = nullptr;
  winrt::check_hresult(SHGetKnownFolderPath(FOLDERID_Programs, 0, nullptr, &programs));
  const auto shortcut = std::filesystem::path(programs) /
                        (identity.installed ? L"Planivro.lnk" : L"Planivro Development.lnk");
  CoTaskMemFree(programs);

  auto link = winrt::create_instance<IShellLinkW>(CLSID_ShellLink);
  auto file = link.as<IPersistFile>();
  if (SUCCEEDED(file->Load(shortcut.c_str(), STGM_READ))) {
    wchar_t current[MAX_PATH] = {};
    if (SUCCEEDED(link->GetPath(current, ARRAYSIZE(current), nullptr, SLGP_RAWPATH)) &&
        _wcsicmp(current, identity.executable.c_str()) == 0) {
      auto properties = link.as<IPropertyStore>();
      PROPVARIANT value{};
      const auto result = properties->GetValue(PKEY_AppUserModel_ID, &value);
      const bool matches = SUCCEEDED(result) && value.vt == VT_LPWSTR &&
                           wcscmp(value.pwszVal, app_id.c_str()) == 0;
      PropVariantClear(&value);
      const auto activator = properties->GetValue(PKEY_AppUserModel_ToastActivatorCLSID, &value);
      const bool has_activator = SUCCEEDED(activator) && value.vt == VT_CLSID &&
                                 IsEqualGUID(*value.puuid, kToastActivator);
      PropVariantClear(&value);
      if (matches && has_activator) return;
    }
  }

  winrt::check_hresult(link->SetPath(identity.executable.c_str()));
  winrt::check_hresult(link->SetWorkingDirectory(identity.executable.parent_path().c_str()));
  auto properties = link.as<IPropertyStore>();
  PROPVARIANT id{};
  winrt::check_hresult(InitPropVariantFromString(app_id.c_str(), &id));
  const auto result = properties->SetValue(PKEY_AppUserModel_ID, id);
  PropVariantClear(&id);
  winrt::check_hresult(result);
  // With protocol activation the stub CLSID retains the toast in Notification Center.
  winrt::check_hresult(InitPropVariantFromCLSID(kToastActivator, &id));
  const auto activator = properties->SetValue(PKEY_AppUserModel_ToastActivatorCLSID, id);
  PropVariantClear(&id);
  winrt::check_hresult(activator);
  winrt::check_hresult(properties->Commit());
  winrt::check_hresult(file->Save(shortcut.c_str(), TRUE));
  SHChangeNotify(SHCNE_CREATE, SHCNF_PATHW | SHCNF_FLUSH, shortcut.c_str(), nullptr);
}

std::wstring AccountGroup(const EncodableValue& value) {
  if (const auto account = std::get_if<std::string>(&value)) {
    return std::wstring(account->begin(), account->end());
  }
  return {};
}

bool NotificationsEnabled(const ToastNotifier& notifier) {
  try {
    return notifier.Setting() == NotificationSetting::Enabled;
  } catch (const winrt::hresult_error& error) {
    // The unpackaged app may not have a Windows settings entry yet. Its
    // schedule is available as soon as its Start menu identity is registered.
    if (error.code() == HRESULT_FROM_WIN32(ERROR_NOT_FOUND)) return true;
    throw;
  }
}

std::string Replace(const EncodableMap& args) {
  const auto group = AccountGroup(args.at(EncodableValue("accountId")));
  const auto& times = std::get<EncodableList>(args.at(EncodableValue("times")));
  const auto identity = CurrentIdentity();
  const auto app_id = identity.AppId();
  EnsureStartMenuIdentity(identity);
  const auto notifier = ToastNotificationManager::CreateToastNotifier(app_id);
  const bool enabled = NotificationsEnabled(notifier);
  bool has_future = false;
  std::map<std::wstring, winrt::Windows::Foundation::DateTime> pending;
  if (!group.empty()) {
    for (const auto& value : times) {
      const auto milliseconds = value.LongValue();
      const auto due = winrt::clock::from_time_t(0) +
                       std::chrono::milliseconds(milliseconds);
      if (due > winrt::clock::now()) {
        has_future = true;
        if (enabled) pending.emplace(std::to_wstring(milliseconds), due);
      }
    }
  }

  for (const auto& scheduled : notifier.GetScheduledToastNotifications()) {
    const std::wstring id(scheduled.Id());
    if (scheduled.Group() == group && pending.erase(id) != 0) {
      continue;
    }
    notifier.RemoveFromSchedule(scheduled);
  }
  try {
    for (const auto& shown : ToastNotificationManager::History().GetHistory(app_id)) {
      if (group.empty() || shown.Group() != group) {
        ToastNotificationManager::History().Remove(shown.Tag(), shown.Group(), app_id);
      }
    }
  } catch (const winrt::hresult_error&) {
    // Some unpackaged apps cannot manage toast history; the toast has no task data.
  }
  if (!enabled && has_future) return "notificationsDenied";
  if (pending.empty()) return "ready";
  RegisterProtocol(identity);
  XmlDocument content;
  content.LoadXml(L"<toast activationType=\"protocol\" launch=\"" +
                  identity.Protocol() + L"://open\">" + kToastXml);
  for (const auto& [id, due] : pending) {
    if (due <= winrt::clock::now()) continue;
    ScheduledToastNotification toast(content, due);
    toast.Id(id);
    toast.Tag(id);
    toast.Group(group);
    notifier.AddToSchedule(toast);
  }
  return "ready";
}
}  // namespace

void SetTaskReminderAppId() {
  try {
    const auto identity = CurrentIdentity();
    SetCurrentProcessExplicitAppUserModelID(identity.AppId().c_str());
  } catch (const winrt::hresult_error&) {
    // The app remains usable, and the reminder channel can report errors later.
  }
}

std::unique_ptr<flutter::MethodChannel<EncodableValue>>
RegisterTaskReminders(flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "planivro/reminders", &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler([](const auto& call, auto result) {
    try {
      if (call.method_name() == "replace") {
        result->Success(EncodableValue(Replace(std::get<EncodableMap>(*call.arguments()))));
      } else if (call.method_name() == "permission") {
        const auto open = reinterpret_cast<INT_PTR>(ShellExecuteW(
            nullptr, L"open", L"ms-settings:notifications", nullptr, nullptr, SW_SHOWNORMAL));
        if (open <= 32) {
          result->Error("reminders_unavailable", "Windows notification settings could not open");
          return;
        }
        result->Success();
      } else {
        result->NotImplemented();
      }
    } catch (const winrt::hresult_error& error) {
      result->Error("reminders_unavailable", winrt::to_string(error.message()));
    } catch (const std::exception& error) {
      result->Error("reminders_unavailable", error.what());
    }
  });
  return channel;
}
