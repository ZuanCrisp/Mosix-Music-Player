#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <windows.h>

#include <dxgi.h>

#include <string>

#include "app_actions.h"
#include "app_links/app_links_plugin_c_api.h"
#include "flutter_window.h"
#include "utils.h"

namespace {

// Per user session, so two signed-in users each get their own instance.
constexpr wchar_t kSingleInstanceMutex[] = L"Local\\com.zuancrisp.mosix.instance";

HWND FindInstanceWindow() {
  HWND window = nullptr;
  // A second file-manager launch can arrive before the first window exists.
  for (int attempt = 0; attempt < 50 && window == nullptr; ++attempt) {
    window = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"Mosix");
    if (window == nullptr) ::Sleep(100);
  }
  return window;
}

// Leaves it to the running app whether its window comes forward, which a
// song that starts playing does not need.
void ForwardActionToInstance(std::string action) {
  const HWND window = FindInstanceWindow();
  if (window == nullptr) return;
  DWORD process = 0;
  ::GetWindowThreadProcessId(window, &process);
  ::AllowSetForegroundWindow(process);
  COPYDATASTRUCT data = {};
  data.dwData = FlutterWindow::kAppActionMessage;
  data.cbData = static_cast<DWORD>(action.size());
  data.lpData = action.data();
  DWORD_PTR response = 0;
  ::SendMessageTimeoutW(window, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data),
                        SMTO_ABORTIFHUNG, 5000, &response);
}

void ForwardAudioToInstance() {
  const HWND window = FindInstanceWindow();
  if (window == nullptr) return;
  const auto* command = ::GetCommandLineW();
  COPYDATASTRUCT data = {};
  data.dwData = FlutterWindow::kOpenAudioMessage;
  data.cbData = static_cast<DWORD>((wcslen(command) + 1) * sizeof(wchar_t));
  data.lpData = const_cast<wchar_t*>(command);
  DWORD_PTR response = 0;
  ::SendMessageTimeoutW(window, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data),
                        SMTO_ABORTIFHUNG, 5000, &response);
  if (::IsIconic(window)) {
    ::ShowWindow(window, SW_RESTORE);
  } else if (!::IsWindowVisible(window)) {
    ::ShowWindow(window, SW_SHOW);
  }
  ::SetForegroundWindow(window);
}

void SetUserRegistryString(const wchar_t* key, const wchar_t* name,
                           const std::wstring& value) {
  ::RegSetKeyValueW(HKEY_CURRENT_USER, key, name, REG_SZ, value.c_str(),
                    static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
}

// A portable copy has no installer to register the current and legacy
// extension callback schemes, so point both per-user handlers at this copy.
void RegisterUrlScheme(const wchar_t* scheme) {
  wchar_t path[MAX_PATH];
  const DWORD length = ::GetModuleFileNameW(nullptr, path, MAX_PATH);
  if (length == 0 || length == MAX_PATH) return;
  const std::wstring executable = L"\"" + std::wstring(path) + L"\"";
  const std::wstring command = executable + L" \"%1\"";
  const std::wstring root = L"Software\\Classes\\" + std::wstring(scheme);
  const std::wstring command_key = root + L"\\shell\\open\\command";
  const std::wstring icon_key = root + L"\\DefaultIcon";

  wchar_t current[MAX_PATH + 16];
  DWORD size = sizeof(current);
  if (::RegGetValueW(HKEY_CURRENT_USER, command_key.c_str(), nullptr,
                     RRF_RT_REG_SZ, nullptr, current,
                     &size) == ERROR_SUCCESS &&
      ::_wcsicmp(current, command.c_str()) == 0) {
    return;
  }
  SetUserRegistryString(root.c_str(), nullptr, L"URL:Mosix Protocol");
  SetUserRegistryString(root.c_str(), L"URL Protocol", L"");
  SetUserRegistryString(icon_key.c_str(), nullptr, executable + L",0");
  SetUserRegistryString(command_key.c_str(), nullptr, command);
}

// Moves %AppData%\zarz\Mosix (and the Local one) to the ZuanCrisp folder
// the version resource now names, before Flutter reads settings from it.
// Runs only while no other instance holds the folder, and never replaces a
// folder that already exists.
void MoveLegacyDataFolder(REFKNOWNFOLDERID folder_id) {
  PWSTR base = nullptr;
  if (FAILED(::SHGetKnownFolderPath(folder_id, 0, nullptr, &base))) return;
  const std::wstring root(base);
  ::CoTaskMemFree(base);
  const std::wstring legacy = root + L"\\zarz\\Mosix";
  const std::wstring company = root + L"\\ZuanCrisp";
  const std::wstring current = company + L"\\Mosix";
  if (::GetFileAttributesW(legacy.c_str()) == INVALID_FILE_ATTRIBUTES ||
      ::GetFileAttributesW(current.c_str()) != INVALID_FILE_ATTRIBUTES) {
    return;
  }
  ::CreateDirectoryW(company.c_str(), nullptr);
  if (::MoveFileExW(legacy.c_str(), current.c_str(), 0)) {
    // Leaves %AppData%\zarz in place only when something else is in it.
    ::RemoveDirectoryW((root + L"\\zarz").c_str());
  }
}

constexpr UINT kAmdVendorId = 0x1002;

// Whether the adapter Direct3D 11 picks by default is an AMD one.
bool DefaultAdapterIsAmd() {
  IDXGIFactory1* factory = nullptr;
  if (FAILED(::CreateDXGIFactory1(__uuidof(IDXGIFactory1),
                                  reinterpret_cast<void**>(&factory)))) {
    return false;
  }
  bool amd = false;
  IDXGIAdapter1* adapter = nullptr;
  if (SUCCEEDED(factory->EnumAdapters1(0, &adapter))) {
    DXGI_ADAPTER_DESC1 description = {};
    amd = SUCCEEDED(adapter->GetDesc1(&description)) &&
          description.VendorId == kAmdVendorId;
    adapter->Release();
  }
  factory->Release();
  return amd;
}

// AMD's Direct3D 11 driver crashes under Impeller, so AMD adapters draw
// with Skia. MOSIX_IMPELLER=1 or 0 overrides the choice.
flutter::ImpellerSwitch ChosenImpellerSwitch() {
  wchar_t forced[8];
  const DWORD length =
      ::GetEnvironmentVariableW(L"MOSIX_IMPELLER", forced, 8);
  if (length == 1 && forced[0] == L'1') {
    return flutter::ImpellerSwitch::Enabled;
  }
  if (length == 1 && forced[0] == L'0') {
    return flutter::ImpellerSwitch::Disabled;
  }
  return DefaultAdapterIsAmd() ? flutter::ImpellerSwitch::Disabled
                               : flutter::ImpellerSwitch::Default;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
<<<<<<< HEAD
  // Single instance. A second launch (for example a mornye:// callback from
=======
  const std::vector<std::string> arguments = GetCommandLineArguments();
  if (arguments.size() == 1 && arguments[0] == kRemoveJumpListArgument) {
    if (SUCCEEDED(::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {
      RemoveJumpList();
      ::CoUninitialize();
    }
    return EXIT_SUCCESS;
  }
  const auto action = AppActionArgument(arguments);

  // Single instance. A second launch (for example a mosix:// callback from
>>>>>>> theirs
  // the browser: the installer and RegisterUrlScheme register
  // `"mosix.exe" "%1"` under HKCU\Software\Classes\mosix) hands its URL
  // to the running window with WM_COPYDATA, raises that window and exits.
  // The installer closes the app before it replaces files, so a
  // /RELAUNCH=1 start finds no instance.
  HANDLE instance_mutex =
      ::CreateMutexW(nullptr, TRUE, kSingleInstanceMutex);
  if (instance_mutex != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    if (action) {
      ForwardActionToInstance(*action);
    } else {
      ForwardAudioToInstance();
      SendAppLinkToInstance();
    }
    ::CloseHandle(instance_mutex);
    return EXIT_SUCCESS;
  }

  ::SetCurrentProcessExplicitAppUserModelID(kAppUserModelId);
  MoveLegacyDataFolder(FOLDERID_RoamingAppData);
  MoveLegacyDataFolder(FOLDERID_LocalAppData);
  RegisterUrlScheme(L"mosix");
  RegisterUrlScheme(L"mornye");

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  project.set_dart_entrypoint_arguments(arguments);
  project.set_impeller_switch(ChosenImpellerSwitch());

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 800);
  if (!window.Create(L"Mosix", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);
  window.RestorePlacement();
  window.OpenAudioFiles(arguments);
  if (action) window.RunAppAction(*action);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  if (instance_mutex != nullptr) {
    ::ReleaseMutex(instance_mutex);
    ::CloseHandle(instance_mutex);
  }
  return EXIT_SUCCESS;
}
