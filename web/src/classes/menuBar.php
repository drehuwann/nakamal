<?php
// web/src/classes/menuBar.php
declare(strict_types=1);

final class MenuBar {
    private const ITEMS = [
        'index.php'  => 'Home',
        'naks.php'   => 'Nakamals',
        'map.php'    => 'Carte',
        'news.php'   => 'Newsletter',
        'login.php'  => 'Connexion',
        'signup.php' => 'Inscription',
    ];

    private string $current;

    public function __construct(?string $current = null) {
        $this->current = $current ?? basename($_SERVER['SCRIPT_NAME'] ?? 'index.php');
    }

    public function render(): string {
	$html = "<nav class=\"main-navigation\" aria-label=\"Navigation principale\">\n";
	$html .= "<ul class=\"menuBar\">\n";
        foreach (self::ITEMS as $href => $label) {
            $safeLabel = htmlspecialchars($label, ENT_QUOTES, 'UTF-8');

            if ($href === $this->current) {
                $html .= "  <li><span class=\"is-current\" aria-current=\"page\">{$safeLabel}</span></li>\n";
            } else {
                $safeHref = htmlspecialchars($href, ENT_QUOTES, 'UTF-8');
                $html .= "  <li><a href=\"{$safeHref}\">{$safeLabel}</a></li>\n";
            }
        }

        return $html . "</ul>\n</nav>\n";
    }
}
