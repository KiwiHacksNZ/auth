# frozen_string_literal: true

class Components::Sidebar < Components::Base
  include Phlex::Rails::Helpers::LinkTo
  include Phlex::Rails::Helpers::CurrentPage

  register_value_helper :current_identity
  register_value_helper :signed_in?
  register_output_helper :copy_to_clipboard
  register_output_helper :vite_image_tag

  def initialize(current_path:)
    @current_path = current_path
  end

  def view_template
    render_mobile_toggle
    render_overlay

    nav(class: "sidebar", id: "sidebar") do
      render_sidebar_brand
      render_navigation
      render_user_section if signed_in?
    end

    render_toggle_script
  end

  private

  def nav_items
    items = [
      { label: t("sidebar.home"), path: root_path, icon: "home" }
    ]

    items << { label: t("sidebar.edit_info"), path: edit_identity_path, icon: "person" }

    # Add verification link if user needs to submit or resubmit (hidden while IDV is disabled)
    if current_identity.present? && current_identity.identity_verification_enabled?
      status = current_identity.verification_status
      if status == "needs_submission" || status == "pending"
        items << {
          label: t("sidebar.verification"),
          path: new_verifications_path,
          icon: status == "pending" ? "clock" : "card-id"
        }
      end
    end

    items << { label: t("sidebar.addresses"), path: addresses_path, icon: "email" }
    items << { label: t("sidebar.security"), path: security_path, icon: "private" }

    # Add developer link if developer mode is enabled or user is a program manager/super admin
    if current_identity.present? && (current_identity.developer_mode? || current_identity.backend_user&.program_manager? || current_identity.backend_user&.super_admin?)
      pending_count = current_identity.pending_collaboration_invitations.count
      items << { label: t("sidebar.developer"), path: developer_apps_path, icon: "code", badge: pending_count }
    end

    items << { label: t("sidebar.docs"), path: docs_path, icon: "docs" }

    if current_identity.present? && current_identity.active_for_backend?
      items << { label: t("sidebar.backend"), path: backend_root_path, icon: "admin" }
    end

    items
  end

  def render_mobile_toggle
    button(
      type: "button",
      class: "sidebar-toggle",
      "aria-label": "Toggle sidebar",
      "aria-controls": "sidebar",
      "aria-expanded": "false"
    ) do
      inline_icon "menu", size: 36, class: "menu-icon"
      inline_icon "view-close", size: 36, class: "close-icon"
    end
  end

  def render_overlay = div(class: "sidebar-overlay")

  def render_navigation
    div(class: "sidebar-nav") do
      nav_items.each do |item|
        render_nav_item(**item)
      end
    end
  end

  def active_nav_item?(path)
    if path == "/"
      @current_path == "/"
    else
      @current_path.start_with?(path.split("/").take(2).join("/"))
    end
  end

  def render_nav_item(label:, path:, icon: nil, badge: nil)
    link_to(path, class: [ "sidebar-nav-item", ("active" if active_nav_item?(path)) ].compact.join(" ")) do
      span(class: "nav-icon") { inline_icon(icon, size: 24) } if icon
      span(class: "nav-label") { label }
      span(class: "nav-badge") { badge.to_s } if badge && badge > 0
    end
  end

  def render_user_section
    div(class: "sidebar-user") do
      render_user_info
      render_logout_button
    end
  end

  def render_user_info
    div(class: "user-info") do
      copy_to_clipboard current_identity.public_id, tooltip_direction: "e", label: "click to copy your account ID..." do
        div(class: "user-avatar") do
          span { current_identity.first_name&.first || "?" }
        end
      end
      div(class: "user-details") do
        div(class: "user-name") do
          plain current_identity.first_name
          whitespace
          plain current_identity.last_name
        end
        div(class: "user-email") { current_identity.primary_email }
      end
    end
  end

  def render_logout_button
    form_with(url: logout_path, method: :delete, class: "logout-form") do
      button(type: "submit", class: "logout-button secondary") do
        plain t "sidebar.logout"
        span(class: "logout-icon") { inline_icon("door-leave", size: 18) }
      end
    end
  end

  def render_sidebar_brand
    div(class: "sidebar-brand") do
      vite_image_tag("images/kh-square.png", alt: "KiwiHacks logo", class: "brand-logo")
      h1 { I18n.t(".brand") }
    end
    render Components::EnvironmentBanner.new
  end

  def render_toggle_script
    script do
      raw safe <<~JS
        (() => {
          const toggle = document.querySelector('.sidebar-toggle');
          const isOpen = () => toggle.getAttribute('aria-expanded') === 'true';
          const setOpen = (open) => {
            toggle.setAttribute('aria-expanded', open);
            document.querySelector('.main-content').inert = open;
            toggle.focus({ preventScroll: true });
          };

          toggle.addEventListener('click', () => setOpen(!isOpen()));
          document.querySelector('.sidebar-overlay').addEventListener('click', () => setOpen(false));
          document.addEventListener('keydown', (event) => {
            if (event.key === 'Escape' && isOpen()) setOpen(false);
          });
          window.matchMedia('(max-width: 768px)').addEventListener('change', () => {
            if (isOpen()) setOpen(false);
          });
        })();
      JS
    end
  end
end
