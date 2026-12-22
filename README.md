# Install rice

Run this in Bash or Zsh on a trusted Linux or macOS machine with curl and Bash.

```sh
installer=$(curl -fsSL https://raw.githubusercontent.com/fderop/public_rice/main/setup.sh) && bash -c "$installer" && exec zsh
```

The installer checks for Git and tries existing HTTPS and SSH access first. If needed, it installs GitHub CLI and asks you to sign in. On a remote machine, open the GitHub link on another device and enter the code. Use an account with access to the private repository.

GitHub CLI keeps your login on the machine. [Without a system credential store](https://cli.github.com/manual/gh_auth_login), it can save the token in plain text. Use a trusted account and machine.

The installer uses apt, dnf, pacman or Homebrew. It requires permission to install missing packages. It clones the private repository into `~/rice` and runs its setup, which replaces managed shell and agent settings and skills. Run the same command again to update a clean checkout on `main`. The installer can change that checkout's origin between SSH and HTTPS to match working access.
