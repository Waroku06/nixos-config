#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>

/* 用 Windows 目录里的 32 位 rundll32 加载同目录的 XP Common Controls 6。 */
int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, WCHAR *arguments, int show)
{
    static const WCHAR runner[] = L"C:\\windows\\rundll32.exe";
    static const WCHAR prefix[] = L"\"C:\\windows\\rundll32.exe\" ";
    STARTUPINFOW startup = {
        .cb = sizeof(startup),
        .dwFlags = STARTF_USESHOWWINDOW,
        .wShowWindow = show,
    };
    PROCESS_INFORMATION process;
    DWORD status = ERROR_GEN_FAILURE;
    size_t length = ARRAYSIZE(prefix) + wcslen(arguments);
    WCHAR *command;

    (void)instance;
    (void)previous;
    command = HeapAlloc(GetProcessHeap(), 0, length * sizeof(*command));
    if (!command)
        return ERROR_OUTOFMEMORY;
    wcscpy(command, prefix);
    wcscat(command, arguments);
    if (!CreateProcessW(runner, command, NULL, NULL, FALSE, 0, NULL, NULL, &startup, &process)) {
        status = GetLastError();
        HeapFree(GetProcessHeap(), 0, command);
        return status;
    }
    HeapFree(GetProcessHeap(), 0, command);
    CloseHandle(process.hThread);
    if (WaitForSingleObject(process.hProcess, INFINITE) == WAIT_OBJECT_0)
        GetExitCodeProcess(process.hProcess, &status);
    CloseHandle(process.hProcess);
    return status;
}
