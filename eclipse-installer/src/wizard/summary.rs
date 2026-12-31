/// Installation summary screen: displays all collected values,
/// requires final yes/no confirmation before proceeding.
/// When any account has no password, an extra explicit confirmation is required.
use crossterm::event::{KeyCode, KeyEvent};
use ratatui::layout::Rect;
use ratatui::text::{Line, Span};
use ratatui::widgets::Paragraph;
use ratatui::Frame;

use crate::config::InstallConfig;
use crate::ui::{
    base_layout, centered_fixed, content_block, draw_footer, draw_header, warning_style,
};

use super::StepResult;

pub struct SummaryScreen {
    passwordless_confirmed: bool,
}

impl SummaryScreen {
    pub fn new() -> Self {
        Self {
            passwordless_confirmed: false,
        }
    }

    pub fn draw(&self, frame: &mut Frame, area: Rect, config: &InstallConfig) {
        let (header, content, footer) = base_layout(area);
        draw_header(frame, header);

        let passwordless = config.has_passwordless_accounts();
        let hints = if passwordless {
            if self.passwordless_confirmed {
                " [y] Confirm passwordless install  [n/Esc] Cancel "
            } else {
                " [y] Review passwordless warning  [n/Esc] Go back "
            }
        } else {
            " [y/Enter] Proceed  [n/Esc] Go back "
        };
        draw_footer(frame, footer, hints);

        let box_area = centered_fixed(68, 24, content);

        let root_pass_str = if config.root_password.is_some() {
            "(set)"
        } else {
            "(none)"
        };
        let user_pass_str = if config.user_password.is_some() {
            "(set)"
        } else {
            "(none)"
        };

        let mut text = vec![
            Line::from(""),
            Line::from("The following will be performed:"),
            Line::from(""),
            Line::from(format!("  Disk:        {}", config.disk)),
            Line::from(format!("  Boot mode:   {}", config.boot_mode_str())),
            Line::from(format!("  Filesystem:  {}", config.fs_type)),
            Line::from(format!("  Hostname:    {}", config.hostname)),
            Line::from(format!("  User:        {}", config.username)),
            Line::from(format!("  Timezone:    {}", config.timezone)),
            Line::from(format!("  Root pass:   {}", root_pass_str)),
            Line::from(format!("  User pass:   {}", user_pass_str)),
            Line::from(""),
        ];

        if passwordless {
            let accounts = config.passwordless_accounts().join(", ");
            text.push(Line::from(Span::styled(
                format!("WARNING: NO password will be set for: {}", accounts),
                warning_style(),
            )));
            if self.passwordless_confirmed {
                text.push(Line::from(Span::styled(
                    "Press 'y' again to confirm. Anyone with local console access can log in.",
                    warning_style(),
                )));
            } else {
                text.push(Line::from(
                    "Press 'y' to confirm passwordless accounts, then press 'y' again.",
                ));
            }
            text.push(Line::from(""));
        }

        text.push(Line::from(Span::styled(
            format!("ALL DATA ON {} WILL BE DESTROYED.", config.disk),
            warning_style(),
        )));
        text.push(Line::from(""));
        text.push(Line::from("Proceed with installation?"));

        let paragraph = Paragraph::new(text)
            .block(content_block("Installation Summary"))
            .alignment(ratatui::layout::Alignment::Center);
        frame.render_widget(paragraph, box_area);
    }

    pub fn handle_input(&mut self, key: KeyEvent, config: &InstallConfig) -> StepResult {
        if config.has_passwordless_accounts() {
            match key.code {
                KeyCode::Char('y') | KeyCode::Char('Y') => {
                    if self.passwordless_confirmed {
                        StepResult::Next
                    } else {
                        self.passwordless_confirmed = true;
                        StepResult::Continue
                    }
                }
                KeyCode::Char('n') | KeyCode::Char('N') | KeyCode::Esc => {
                    self.passwordless_confirmed = false;
                    StepResult::Back
                }
                _ => StepResult::Continue,
            }
        } else {
            match key.code {
                KeyCode::Char('y') | KeyCode::Char('Y') | KeyCode::Enter => StepResult::Next,
                KeyCode::Char('n') | KeyCode::Char('N') | KeyCode::Esc => StepResult::Back,
                _ => StepResult::Continue,
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crossterm::event::KeyModifiers;

    fn key(code: KeyCode) -> KeyEvent {
        KeyEvent::new(code, KeyModifiers::NONE)
    }

    #[test]
    fn passwordless_install_requires_two_explicit_confirmations() {
        let mut config = InstallConfig::new("/run/dynamod/live/squash".to_string());
        config.username = "alice".to_string();
        let mut screen = SummaryScreen::new();

        assert_eq!(
            screen.handle_input(key(KeyCode::Enter), &config),
            StepResult::Continue
        );
        assert_eq!(
            screen.handle_input(key(KeyCode::Char('y')), &config),
            StepResult::Continue
        );
        assert_eq!(
            screen.handle_input(key(KeyCode::Char('y')), &config),
            StepResult::Next
        );
    }

    #[test]
    fn cancel_resets_passwordless_confirmation() {
        let mut config = InstallConfig::new("/run/dynamod/live/squash".to_string());
        config.username = "alice".to_string();
        let mut screen = SummaryScreen::new();

        assert_eq!(
            screen.handle_input(key(KeyCode::Char('y')), &config),
            StepResult::Continue
        );
        assert_eq!(
            screen.handle_input(key(KeyCode::Char('n')), &config),
            StepResult::Back
        );
        assert_eq!(
            screen.handle_input(key(KeyCode::Char('y')), &config),
            StepResult::Continue
        );
    }

    #[test]
    fn normal_install_confirms_with_one_keypress() {
        let mut config = InstallConfig::new("/run/dynamod/live/squash".to_string());
        config.username = "alice".to_string();
        config.root_password = Some("secret".to_string());
        config.user_password = Some("secret".to_string());
        let mut screen = SummaryScreen::new();

        assert_eq!(
            screen.handle_input(key(KeyCode::Char('y')), &config),
            StepResult::Next
        );
    }
}
