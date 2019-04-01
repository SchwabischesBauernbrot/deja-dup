/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*- */
/*
    This file is part of Déjà Dup.
    For copyright information, see AUTHORS.

    Déjà Dup is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    Déjà Dup is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with Déjà Dup.  If not, see <http://www.gnu.org/licenses/>.
*/

using GLib;

internal class ToolInstance : Object
{
  public string name { get; construct; }

  public signal void done(bool success, bool cancelled);
  public signal void exited(int code);

  public async void start(List<string> argv_in, List<string>? envp_in,
                          bool as_root = false)
  {
    try {
      /* Make deep copies of the lists, so if our caller doesn't yield, the
         lists won't be invalidated. */
      var argv = argv_in.copy_deep((CopyFunc) Object.ref);
      var envp = envp_in.copy_deep((CopyFunc) Object.ref);
      if (!yield start_internal(argv, envp, as_root))
        done(false, false);
    }
    catch (Error e) {
      handle_start_error(e);
      done(false, false);
    }
  }

  public bool is_started()
  {
    return (int)child_pid > 0;
  }

  public void cancel()
  {
    if (is_started())
      kill_child();
    else
      done(false, true);
  }

  public void pause()
  {
    if (is_started())
      stop_child();
  }

  public void resume()
  {
    if (is_started())
      cont_child();
  }

  protected List<string> add_public_args(List<string> argv)
  {
    return argv;
  }

  protected List<string> add_private_args(List<string> argv)
  {
    return argv;
  }

  protected void handle_start_error(Error e)
  {
  }

  uint watch_id;
  Pid child_pid;
  int[] pipes;
  DataInputStream reader;
  File logfile;
  IOStream logstream;
  File scriptfile;
  bool process_done;
  int status;
  bool processed_a_message;
  bool verbose;
  construct {
    pipes = new int[2];
    pipes[0] = pipes[1] = -1;
  }

  ~ToolInstance()
  {
    if (watch_id != 0)
      Source.remove(watch_id);

    if (is_started()) {
      debug("%s (%i) process killed\n", name, (int)child_pid);
      kill_child();
    }

    try {
      if (scriptfile != null)
        scriptfile.delete(null);
    }
    catch (Error e) {warning("%s\n", e.message);}
  }

  void kill_child() {
    Posix.kill((Posix.pid_t)child_pid, Posix.Signal.KILL);
  }

  void stop_child() {
    Posix.kill((Posix.pid_t)child_pid, Posix.Signal.STOP);
  }

  void cont_child() {
    Posix.kill((Posix.pid_t)child_pid, Posix.Signal.CONT);
  }

  async bool start_internal(List<string> argv_in, List<string>? envp_in,
                            bool as_root) throws Error
  {
    var verbose_str = Environment.get_variable("DEJA_DUP_DEBUG");
    if (verbose_str != null && int.parse(verbose_str) > 0)
      verbose = true;

    if (as_root) {
      var settings = DejaDup.get_settings();
      if (!settings.get_boolean(DejaDup.ROOT_PROMPT_KEY))
        as_root = false;
    }

    // Copy current environment, add custom variables
    var myenv = Environment.list_variables();
    int myenv_len = 0;
    while (myenv[myenv_len] != null)
      ++myenv_len;

    var env_len = myenv_len + envp_in.length();
    string[] real_envp = new string[env_len + 1];
    int i = 0;
    for (; i < myenv_len; ++i)
      real_envp[i] = "%s=%s".printf(myenv[i], Environment.get_variable(myenv[i]));
    foreach (string env in envp_in)
      real_envp[i++] = env;
    real_envp[i] = null;

    argv = add_public_args(argv);

    // Grab version of command line to show user
    string user_cmd = null;
    foreach(string a in argv) {
      if (a == null)
        break;
      if (user_cmd == null)
        user_cmd = a;
      else
        user_cmd = "%s %s".printf(user_cmd, Shell.quote(a));
    }

    // Add logging argument (after building user-visible command above, as we
    // don't want users to try to use --log-fd on console and get errors)
    if (as_root) {
      // Make log file
      logfile = File.new_tmp(Config.PACKAGE + "-XXXXXX", out logstream);
      argv.append("--log-file=%s".printf(logfile.get_path()));
    }
    else {
      // Open pipes to communicate with subprocess
      if (Posix.pipe(pipes) != 0)
        return false;

      argv.append("--log-fd=%d".printf(pipes[1]));
    }

    argv = add_private_args(argv);

    // Run as root if needed
    if (as_root &&
        Environment.find_program_in_path("pkexec") != null) {
      // Set environment variables for subprocess here because pkexec reserves
      // the right to strip them.
      StringBuilder args = new StringBuilder();
      foreach (string env in envp_in)
        args.append("%s\n".printf(env));

      IOStream iostream;
      scriptfile = File.new_tmp(Config.PACKAGE + "-XXXXXX", out iostream);
      yield iostream.get_output_stream().write_all_async(args.data, Priority.DEFAULT, null, null);

      argv.prepend(scriptfile.get_path());
      argv.prepend(Path.build_filename(Config.PKG_LIBEXEC_DIR, "duplicity"));
      argv.prepend("pkexec");
    }

    string[] real_argv = new string[argv.length()];
    i = 0;
    foreach(string a in argv)
      real_argv[i++] = a;

    Process.spawn_async_with_pipes(null, real_argv, real_envp,
                        SpawnFlags.SEARCH_PATH |
                        SpawnFlags.DO_NOT_REAP_CHILD |
                        SpawnFlags.LEAVE_DESCRIPTORS_OPEN |
                        SpawnFlags.STDOUT_TO_DEV_NULL |
                        SpawnFlags.STDERR_TO_DEV_NULL,
                        () => {
                          // Drop support for /dev/tty inside duplicity.
                          // See our PASSPHRASE handling for more info.
                          Posix.setsid();
                        }, out child_pid, null, null, null);

    debug("Running the following duplicity (%i) command: %s\n", (int)child_pid, user_cmd);

    watch_id = ChildWatch.add(child_pid, spawn_finished);

    if (pipes[1] != -1)
      Posix.close(pipes[1]);

    yield read_log();
    return true;
  }

  async void read_log_lines()
  {
    /*
     * Process data from stream that is returned by read_log
     *
     * As reader returns lines that are outputed by the tool, read_log_lines makes sure
     * that data is processed at right speed and passes that data along the chain of functions.
     */
    List<string> stanza = new List<string>();
    while (reader != null) {
      try {
        var line = yield reader.read_line_async(Priority.DEFAULT, null, null);
        if (line == null) { // EOF
          if (process_done) {
            send_done_for_status();
            break;
          }
          else {
            // We're reading faster than the tool can provide.  Wait a bit
            // before trying again.
            Timeout.add_seconds(1, () => {read_log_lines.begin(); return false;});
            return; // skip cleanup at bottom of this function
          }
        }
        if (line != "") {
          if (verbose)
            print("DUPLICITY: %s\n", line);
          stanza.append(line);
        }
        else if (stanza != null) {
          if (verbose)
            print("\n"); // breather

          process_stanza(stanza);
          stanza = new List<string>();
        }
      }
      catch (Error err) {
        warning("%s\n", err.message);
        break;
      }
    }

    reader = null;
    if (logfile != null) {
      try {
        logfile.delete(null);
      }
      catch (Error e2) {warning("%s\n", e2.message);}
    }

    unref();
  }

  async void read_log()
  {
   /*
    * Asynchronous reading of the instance's log via stream
    *
    * Stream initiated either from log file or pipe
    */
    InputStream stream;

    if (logstream != null)
      stream = logstream.get_input_stream();
    else
      stream = new UnixInputStream(pipes[0], true);

    reader = new DataInputStream(stream);

    // This loop goes on while rest of class is doing its work.  We ref
    // it to make sure that the rest of the class doesn't drop from under us.
    ref();
    yield read_log_lines();
  }

  void spawn_finished(Pid pid, int status)
  {
    this.status = status;

    if (Process.if_exited(status)) {
      var exitval = Process.exit_status(status);
      debug("%s (%i) exited with value %i\n", name, (int)pid, exitval);
    }
    else {
      debug("%s (%i) process killed\n", name, (int)pid);
    }

    watch_id = 0;
    Process.close_pid(pid);

    process_done = true;
    if (reader == null)
      send_done_for_status();
  }

  void send_done_for_status()
  {
    bool success = Process.if_exited(status) && Process.exit_status(status) == 0;
    bool cancelled = !Process.if_exited(status);

    if (Process.if_exited(status) && !processed_a_message &&
        (Process.exit_status(status) == 126 || // pkexec returns 126 on cancel
         Process.exit_status(status) == 127))  // and 127 on bad password
      cancelled = true;

    if (Process.if_exited(status))
      exited(Process.exit_status(status));

    child_pid = (Pid)0;
    done(success, cancelled);
  }
}
