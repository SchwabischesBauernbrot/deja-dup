/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

internal class Rclone : Object
{
  static string fill_envp_from_google(DejaDup.BackendGoogle google_backend, ref List<string> envp)
  {
    envp.append("RCLONE_DRIVE_CLIENT_ID=" + Config.GOOGLE_CLIENT_ID);
    envp.append("RCLONE_DRIVE_TOKEN=" + google_backend.full_token);
    envp.append("RCLONE_DRIVE_SCOPE=drive.file");
    envp.append("RCLONE_DRIVE_USE_TRASH=false");
    return ":drive:" + google_backend.get_folder();
  }

  static string fill_envp_from_microsoft(DejaDup.BackendMicrosoft microsoft_backend, ref List<string> envp)
  {
    envp.append("RCLONE_ONEDRIVE_CLIENT_ID=" + Config.MICROSOFT_CLIENT_ID);
    envp.append("RCLONE_ONEDRIVE_TOKEN=" + microsoft_backend.full_token);
    envp.append("RCLONE_ONEDRIVE_DRIVE_ID=" + microsoft_backend.drive_id);
    envp.append("RCLONE_ONEDRIVE_DRIVE_TYPE=personal");
    return ":onedrive:" + microsoft_backend.get_folder();
  }

  public static string? fill_envp_from_backend(DejaDup.Backend backend, ref List<string> envp)
  {
    var google_backend = backend as DejaDup.BackendGoogle;
    if (google_backend != null)
      return fill_envp_from_google(google_backend, ref envp);

    var microsoft_backend = backend as DejaDup.BackendMicrosoft;
    if (microsoft_backend != null)
      return fill_envp_from_microsoft(microsoft_backend, ref envp);

    return null;
  }

  public static string rclone_command()
  {
    var testing_str = Environment.get_variable("DEJA_DUP_TESTING");
    if (testing_str != null && int.parse(testing_str) > 0)
      return "rclone";
    else
      return Config.RCLONE_COMMAND;
  }

  static async Subprocess? run(DejaDup.Backend backend, string[] argv)
  {
    var envp = new List<string>();
    var target = Rclone.fill_envp_from_backend(backend, ref envp);

    var launcher = new SubprocessLauncher(
      SubprocessFlags.STDOUT_PIPE | SubprocessFlags.STDERR_SILENCE
    );
    launcher.set_environ(DejaDup.copy_env(envp));

    // Gather args
    var args = new StrvBuilder();
    args.add(Rclone.rclone_command());
    args.addv(argv);
    args.add(target);

    // Launch it!
    try {
      return launcher.spawnv(args.end());
    } catch (Error err) {
      warning("Could not launch Rclone: %s", err.message);
      return null;
    }
  }

  public static async void get_space(DejaDup.Backend backend, out uint64 free, out uint64 total)
  {
    free = DejaDup.Backend.INFINITE_SPACE;
    total = DejaDup.Backend.INFINITE_SPACE;

    var rclone = yield Rclone.run(backend, {"about", "--json"});
    if (rclone == null)
      return;

    // Parse stdout
    var stdout_raw = rclone.get_stdout_pipe();
    var parser = new Json.Parser();
    try {
      yield parser.load_from_stream_async(stdout_raw);
    } catch (Error err) {
      warning("Could not parse rclone about: %s", err.message);
      return;
    } finally {
      rclone.force_exit();
    }

    var reader = new Json.Reader(parser.get_root());

    if (reader.read_member("free")) {
      var parsed = reader.get_int_value();
      if (parsed > 0)
        free = parsed;
      reader.end_member();
    }

    if (reader.read_member("total")) {
      var parsed = reader.get_int_value();
      if (parsed > 0)
        total = parsed;
      reader.end_member();
    }
  }

  public static async List<string> list_files(DejaDup.Backend backend, int max)
  {
    var rclone = yield Rclone.run(backend, {"lsf"});
    if (rclone == null)
      return new List<string>();

    // Grab stdout
    var stdout_raw = rclone.get_stdout_pipe();
    var stdout = new DataInputStream(stdout_raw);

    // And gather up the first `max` lines
    var files = new List<string>();
    for (int i = 0; i < max; i++) {
      try {
        var line = yield stdout.read_line_utf8_async(Priority.LOW);
        if (line == null)
          break;
        if (line.data[line.length - 1] == '/')
          line.data[line.length - 1] = 0;
        files.append(line);
      } catch (Error err) {
        warning("Could not parse Rclone output: %s", err.message);
        break;
      }
    }

    rclone.force_exit();
    return files;
  }
}
