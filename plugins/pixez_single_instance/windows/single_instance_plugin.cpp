#include "single_instance_plugin.h"

#include <aclapi.h>
#include <sddl.h>

#include <cstring>
#include <limits>
#include <string>
#include <thread>
#include <vector>

using namespace std;
using namespace flutter;

namespace {

class ScopedHandle {
 public:
  explicit ScopedHandle(HANDLE handle = nullptr) : handle_(handle) {}
  ~ScopedHandle() { reset(); }

  ScopedHandle(const ScopedHandle &) = delete;
  ScopedHandle &operator=(const ScopedHandle &) = delete;

  HANDLE get() const { return handle_; }
  HANDLE *receive() {
    reset();
    return &handle_;
  }
  bool valid() const {
    return handle_ != nullptr && handle_ != INVALID_HANDLE_VALUE;
  }

  void reset(HANDLE new_handle = nullptr) {
    if (valid()) {
      CloseHandle(handle_);
    }
    handle_ = new_handle;
  }

 private:
  HANDLE handle_;
};

template <typename T>
class ScopedLocalMem {
 public:
  explicit ScopedLocalMem(T ptr = nullptr) : ptr_(ptr) {}
  ~ScopedLocalMem() { reset(); }

  ScopedLocalMem(const ScopedLocalMem &) = delete;
  ScopedLocalMem &operator=(const ScopedLocalMem &) = delete;

  T get() const { return ptr_; }
  T *receive() {
    reset();
    return &ptr_;
  }

  void reset(T new_ptr = nullptr) {
    if (ptr_ != nullptr) {
      LocalFree(ptr_);
    }
    ptr_ = new_ptr;
  }

 private:
  T ptr_;
};

class ScopedImpersonation {
 public:
  explicit ScopedImpersonation(bool active) : active_(active) {}
  ~ScopedImpersonation() {
    if (active_) {
      RevertToSelf();
    }
  }

  ScopedImpersonation(const ScopedImpersonation &) = delete;
  ScopedImpersonation &operator=(const ScopedImpersonation &) = delete;

 private:
  bool active_;
};

bool IsSafeSidString(const std::wstring &sidString) {
  if (sidString.empty()) {
    return false;
  }
  for (wchar_t ch : sidString) {
    const bool is_digit = (ch >= L'0' && ch <= L'9');
    const bool is_valid = is_digit || ch == L'S' || ch == L'-';
    if (!is_valid) {
      return false;
    }
  }
  return true;
}

bool GetTokenUserSid(HANDLE hToken, std::vector<BYTE> *sidBuffer) {
  if (hToken == nullptr || hToken == INVALID_HANDLE_VALUE || sidBuffer == nullptr) {
    return false;
  }

  DWORD requiredSize = 0;
  if (GetTokenInformation(hToken, TokenUser, nullptr, 0, &requiredSize) != FALSE) {
    return false;
  }
  if (GetLastError() != ERROR_INSUFFICIENT_BUFFER || requiredSize == 0) {
    return false;
  }

  std::vector<BYTE> tokenInfo(requiredSize);
  if (!GetTokenInformation(hToken, TokenUser, tokenInfo.data(), requiredSize, &requiredSize)) {
    return false;
  }

  const auto *tokenUser = reinterpret_cast<const TOKEN_USER *>(tokenInfo.data());
  if (tokenUser->User.Sid == nullptr || !IsValidSid(tokenUser->User.Sid)) {
    return false;
  }

  const DWORD sidLength = GetLengthSid(tokenUser->User.Sid);
  if (sidLength == 0) {
    return false;
  }

  sidBuffer->resize(sidLength);
  if (!CopySid(sidLength, sidBuffer->data(), tokenUser->User.Sid)) {
    sidBuffer->clear();
    return false;
  }

  return true;
}

bool VerifyProcessUserSid(DWORD processId, PSID expectedUserSid) {
  if (processId == 0 || expectedUserSid == nullptr || !IsValidSid(expectedUserSid)) {
    return false;
  }

  ScopedHandle hProcess(OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, processId));
  if (!hProcess.valid()) {
    return false;
  }

  ScopedHandle hToken;
  if (!OpenProcessToken(hProcess.get(), TOKEN_QUERY, hToken.receive())) {
    return false;
  }

  std::vector<BYTE> peerSidBuffer;
  if (!GetTokenUserSid(hToken.get(), &peerSidBuffer)) {
    return false;
  }

  return EqualSid(reinterpret_cast<PSID>(peerSidBuffer.data()), expectedUserSid) != FALSE;
}

}  // namespace

LPCTSTR SingleInstance::name = TEXT("pixez");
LPCTSTR SingleInstance::pipePrefix = TEXT("\\\\.\\pipe\\");

std::wstring SingleInstance::FormatScopedPipeName(const std::wstring &sidString, DWORD sessionId) {
  if (!IsSafeSidString(sidString)) {
    return std::wstring();
  }
  return std::wstring(L"\\\\.\\pipe\\pixez-") + sidString + L"-" + std::to_wstring(sessionId);
}

std::wstring SingleInstance::BuildOwnerOnlyPipeSddl(const std::wstring &sidString) {
  if (!IsSafeSidString(sidString)) {
    return std::wstring();
  }
  return std::wstring(L"O:") + sidString + L"D:P(A;;GA;;;" + sidString + L")";
}

bool SingleInstance::GetCurrentUserPipeContext(
    std::wstring *pipeName,
    std::wstring *sidString,
    std::vector<BYTE> *userSidBuffer) {
  if (pipeName == nullptr || sidString == nullptr || userSidBuffer == nullptr) {
    return false;
  }

  pipeName->clear();
  sidString->clear();
  userSidBuffer->clear();

  ScopedHandle hToken;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, hToken.receive())) {
    return false;
  }

  std::vector<BYTE> sidBuffer;
  if (!GetTokenUserSid(hToken.get(), &sidBuffer)) {
    return false;
  }

  ScopedLocalMem<LPWSTR> rawSidString;
  if (!ConvertSidToStringSidW(reinterpret_cast<PSID>(sidBuffer.data()), rawSidString.receive()) ||
      rawSidString.get() == nullptr) {
    return false;
  }

  DWORD sessionId = 0;
  if (!ProcessIdToSessionId(GetCurrentProcessId(), &sessionId)) {
    return false;
  }

  std::wstring sid(rawSidString.get());
  std::wstring scopedName = FormatScopedPipeName(sid, sessionId);
  if (scopedName.empty()) {
    return false;
  }

  *pipeName = std::move(scopedName);
  *sidString = std::move(sid);
  *userSidBuffer = std::move(sidBuffer);
  return true;
}

HANDLE SingleInstance::CreateHardenedPipeServer(
    const std::wstring &pipeName,
    const std::wstring &sidString) {
  if (pipeName.empty()) {
    return INVALID_HANDLE_VALUE;
  }

  const std::wstring sddl = BuildOwnerOnlyPipeSddl(sidString);
  if (sddl.empty()) {
    return INVALID_HANDLE_VALUE;
  }

  ScopedLocalMem<PSECURITY_DESCRIPTOR> securityDescriptor;
  if (!ConvertStringSecurityDescriptorToSecurityDescriptorW(
          sddl.c_str(),
          SDDL_REVISION_1,
          securityDescriptor.receive(),
          nullptr) ||
      securityDescriptor.get() == nullptr) {
    return INVALID_HANDLE_VALUE;
  }

  SECURITY_ATTRIBUTES sa = {};
  sa.nLength = sizeof(sa);
  sa.lpSecurityDescriptor = securityDescriptor.get();
  sa.bInheritHandle = FALSE;

  return CreateNamedPipeW(
      pipeName.c_str(),
      PIPE_ACCESS_INBOUND | FILE_FLAG_FIRST_PIPE_INSTANCE,
      PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT | PIPE_REJECT_REMOTE_CLIENTS,
      1,
      0,
      0,
      NMPWAIT_USE_DEFAULT_WAIT,
      &sa);
}

bool SingleInstance::VerifyPipeServerOwner(HANDLE hPipe, PSID expectedUserSid) {
  if (hPipe == nullptr || hPipe == INVALID_HANDLE_VALUE ||
      expectedUserSid == nullptr || !IsValidSid(expectedUserSid)) {
    return false;
  }

  PSID ownerSid = nullptr;
  ScopedLocalMem<PSECURITY_DESCRIPTOR> securityDescriptor;
  const DWORD secResult = GetSecurityInfo(
      hPipe,
      SE_KERNEL_OBJECT,
      OWNER_SECURITY_INFORMATION,
      &ownerSid,
      nullptr,
      nullptr,
      nullptr,
      securityDescriptor.receive());
  if (secResult == ERROR_SUCCESS && ownerSid != nullptr && IsValidSid(ownerSid) &&
      EqualSid(ownerSid, expectedUserSid) != FALSE) {
    return true;
  }

  DWORD serverProcessId = 0;
  if (!GetNamedPipeServerProcessId(hPipe, &serverProcessId)) {
    return false;
  }

  return VerifyProcessUserSid(serverProcessId, expectedUserSid);
}

bool SingleInstance::VerifyPipeClientUser(HANDLE hPipe, PSID expectedUserSid) {
  if (hPipe == nullptr || hPipe == INVALID_HANDLE_VALUE ||
      expectedUserSid == nullptr || !IsValidSid(expectedUserSid)) {
    return false;
  }

  if (ImpersonateNamedPipeClient(hPipe)) {
    ScopedImpersonation impersonationGuard(true);
    ScopedHandle hClientToken;
    if (!OpenThreadToken(GetCurrentThread(), TOKEN_QUERY, TRUE, hClientToken.receive())) {
      return false;
    }

    std::vector<BYTE> clientSidBuffer;
    if (!GetTokenUserSid(hClientToken.get(), &clientSidBuffer)) {
      return false;
    }

    return EqualSid(reinterpret_cast<PSID>(clientSidBuffer.data()), expectedUserSid) != FALSE;
  }

  DWORD clientProcessId = 0;
  if (!GetNamedPipeClientProcessId(hPipe, &clientProcessId)) {
    return false;
  }

  return VerifyProcessUserSid(clientProcessId, expectedUserSid);
}

void SingleInstance::Initialize(BinaryMessenger *messenger, const StandardMethodCodec *codec)
{
  string channelName = "pixez/single_instance";

  EventChannel<EncodableValue> channel(messenger, channelName, codec);

  OutputDebugString(TEXT("Initialize SingleInstance\n"));

  channel.SetStreamHandler(
      make_unique<StreamHandlerFunctions<EncodableValue>>(
          &SingleInstance::onListen,
          &SingleInstance::onCancel));
}

HANDLE SingleInstance::SetMutex(const char* arguments)
{
  auto hMutex = CreateMutex(nullptr, FALSE, name);
  if (hMutex == nullptr)
    return INVALID_HANDLE_VALUE;

  if (WaitForSingleObject(hMutex, 0) == WAIT_OBJECT_0)
    return hMutex;
  CloseHandle(hMutex);

  std::wstring pipeName;
  std::wstring sidString;
  std::vector<BYTE> userSidBuffer;
  if (!GetCurrentUserPipeContext(&pipeName, &sidString, &userSidBuffer))
    return INVALID_HANDLE_VALUE;

  // 判断是否有可以利用的命名管道
  if (!WaitNamedPipeW(pipeName.c_str(), NMPWAIT_USE_DEFAULT_WAIT))
    return INVALID_HANDLE_VALUE;

  ScopedHandle hPipe(CreateFileW(
      pipeName.c_str(),
      GENERIC_WRITE | READ_CONTROL,
      0,
      nullptr,
      OPEN_EXISTING,
      SECURITY_SQOS_PRESENT | SECURITY_IDENTIFICATION,
      nullptr));

  if (!hPipe.valid())
    return INVALID_HANDLE_VALUE;

  if (!VerifyPipeServerOwner(hPipe.get(), reinterpret_cast<PSID>(userSidBuffer.data()))) {
    OutputDebugStringW(L"SingleInstance::SetMutex: Rejected pipe server with unexpected owner\n");
    return INVALID_HANDLE_VALUE;
  }

  if (arguments != nullptr) {
    const size_t length = std::strlen(arguments);
    if (length <= (std::numeric_limits<DWORD>::max)()) {
      DWORD resultSize = 0;
      WriteFile(hPipe.get(), arguments, static_cast<DWORD>(length), &resultSize, nullptr);
    }
  }

  return INVALID_HANDLE_VALUE;
}

unique_ptr<StreamHandlerError<EncodableValue>>
SingleInstance::onListen(
    const EncodableValue *arguments,
    unique_ptr<EventSink<EncodableValue>> &&events)
{
  thread t{sentEvent, std::move(events)};
  t.detach();

  return nullptr;
}

unique_ptr<StreamHandlerError<EncodableValue>>
SingleInstance::onCancel(
    const EncodableValue *arguments)
{
  return nullptr;
}

void SingleInstance::sentEvent(
    unique_ptr<EventSink<EncodableValue>> &&event)
{
  std::wstring pipeName;
  std::wstring sidString;
  std::vector<BYTE> userSidBuffer;
  if (!GetCurrentUserPipeContext(&pipeName, &sidString, &userSidBuffer)) {
    OutputDebugStringW(L"SingleInstance::sentEvent: Failed to resolve user pipe context\n");
    return;
  }

  OutputDebugString(TEXT("SingleInstance CreateNamedPipe\n"));
  ScopedHandle hPipe(CreateHardenedPipeServer(pipeName, sidString));
  if (!hPipe.valid()) {
    OutputDebugStringW(L"SingleInstance::sentEvent: CreateHardenedPipeServer failed\n");
    return;
  }

  const DWORD kBufferSize = 512;
  BYTE buffer[kBufferSize];
  DWORD resultSize = 0;
  while (true)
  {
    OutputDebugString(TEXT("SingleInstance::SentEvent: Waiting Connect...\n"));
    const BOOL connected = ConnectNamedPipe(hPipe.get(), nullptr);
    if (!connected && GetLastError() != ERROR_PIPE_CONNECTED)
    {
      OutputDebugString(TEXT("Unknown Error\n"));
      continue;
    }

    if (!ReadFile(hPipe.get(), buffer, kBufferSize, &resultSize, nullptr))
    {
      OutputDebugString(TEXT("SingleInstance::SentEvent: ReadFile failed\n"));
      DisconnectNamedPipe(hPipe.get());
      continue;
    }

    if (!VerifyPipeClientUser(hPipe.get(), reinterpret_cast<PSID>(userSidBuffer.data())))
    {
      OutputDebugStringW(L"SingleInstance::SentEvent: Rejected unauthorized pipe client\n");
      DisconnectNamedPipe(hPipe.get());
      continue;
    }

    string str{reinterpret_cast<char *>(buffer), resultSize};

    OutputDebugStringA((str + "\n").c_str());

    event.get()
        ->Success(EncodableValue(str));

    DisconnectNamedPipe(hPipe.get());
  }
}
