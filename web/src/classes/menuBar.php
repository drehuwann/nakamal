<?php
// web/src/classes/menuBar.php

declare(strict_types=1);

final class MenuBar {
    private const ITEMS = [
        'index.php'	=> 'Accueil',
        'naks.php'	=> 'Nakamals',
        'map.php'	=> 'Carte',
        'news.php'	=> 'Newsletter',
        'login.php'	=> 'Connexion',
        'operator.php'	=> 'Espace exploitant',
        'devs.php'	=> 'Développeurs',
    ];

    private string $current;

    public function __construct(?string $current = null) {
        $this->current = $current
            ?? basename($_SERVER['SCRIPT_NAME'] ?? 'index.php');
    }

    public function render(): string {
        $html = '<header class="site-header">';

        // Logo and site title
        $html .= '<a class="site-brand" href="index.php">';
	$html .= '<img src="/images/nakamal-logo-1024.png" alt="nakamals.nc">';
        $html .= '<span class="site-title">nakamals.nc</span>';
        $html .= '</a>';

        // Hamburger menu (no JavaScript)
	$html .= '<details class="menu-toggle">';
	$html .= '<summary aria-label="Ouvrir le menu">';
	    $html .= '<svg class="hamburger-icon" viewBox="0 0 30 30"'
		. ' xmlns="http://www.w3.org/2000/svg" aria-hidden="true">';
		$html .= '<path d="M3 7 H27 M3 15 H27 M3 23 H27"'
		. ' fill="none" stroke="#ffffff" stroke-width="3"'
		. ' stroke-linecap="round"/>';
	    $html .= '</svg>';
	$html .= '</summary>';
        $html .= '<nav class="main-navigation" aria-label="Navigation principale">';
        $html .= '<ul class="menuBar">';

        foreach (self::ITEMS as $href => $label) {
            $safeLabel = htmlspecialchars($label, ENT_QUOTES, 'UTF-8');
            $safeHref = htmlspecialchars($href, ENT_QUOTES, 'UTF-8');
            if ($href === $this->current) {
                $html .= '<li><span class="is-current" aria-current="page">'
                    . $safeLabel . '</span></li>';
            } else {
                $html .= '<li><a href="' . $safeHref . '">'
                    . $safeLabel . '</a></li>';
            }
        }
        $html .= '</ul></nav></details>';
        $html .= '</header>';
        return $html;
    }
}
