#include "process.h"

#include <chrono>
#include <csignal>
#include <cstring>
#include <fcntl.h>
#include <poll.h>
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

ProcessResult run_process(const std::vector<std::string> &command, const std::string &folder,
        const std::map<std::string, std::string> &environment, double seconds) {
    ProcessResult result;
    std::vector<char *> arguments;
    for (const std::string &a : command) {
        arguments.push_back(const_cast<char *>(a.c_str()));
    }
    arguments.push_back(nullptr);

    std::vector<std::string> variables;
    for (char **v = environ; *v; v++) {
        std::string variable = *v;
        if (!environment.count(variable.substr(0, variable.find('=')))) {
            variables.push_back(variable);
        }
    }
    for (auto &[name, value] : environment) {
        variables.push_back(name + "=" + value);
    }
    std::vector<char *> variable_pointers;
    for (std::string &v : variables) {
        variable_pointers.push_back(v.data());
    }
    variable_pointers.push_back(nullptr);

    int ends[2];
    if (pipe(ends) != 0) {
        result.output = strerror(errno);
        return result;
    }
    fcntl(ends[0], F_SETFD, FD_CLOEXEC);
    fcntl(ends[1], F_SETFD, FD_CLOEXEC);
    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"  // the replacement needs macOS 26
    posix_spawn_file_actions_addchdir_np(&actions, folder.c_str());
#pragma clang diagnostic pop
    posix_spawn_file_actions_adddup2(&actions, ends[1], STDOUT_FILENO);
    posix_spawn_file_actions_adddup2(&actions, ends[1], STDERR_FILENO);
    pid_t pid = 0;
    int failure = posix_spawn(&pid, command[0].c_str(), &actions, nullptr, arguments.data(), variable_pointers.data());
    posix_spawn_file_actions_destroy(&actions);
    close(ends[1]);
    if (failure) {
        close(ends[0]);
        result.output = command[0] + ": " + strerror(failure);
        return result;
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::duration<double>(seconds);
    char buffer[4096];
    while (true) {
        auto left = std::chrono::duration_cast<std::chrono::milliseconds>(deadline - std::chrono::steady_clock::now()).count();
        pollfd wait{ ends[0], POLLIN, 0 };
        int ready = left > 0 ? poll(&wait, 1, int(left)) : 0;
        if (ready < 0 && errno == EINTR) {
            continue;
        }
        if (ready <= 0) {
            result.timed_out = true;
            kill(pid, SIGKILL);
            break;
        }
        ssize_t count = read(ends[0], buffer, sizeof buffer);
        if (count <= 0) {
            break;
        }
        result.output.append(buffer, size_t(count));
    }
    close(ends[0]);
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {
    }
    result.code = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    return result;
}
