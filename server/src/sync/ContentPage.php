<?php
declare(strict_types=1);

namespace Planivro\Sync;

use PDO;
use Planivro\Shared\Database;

final class ContentPage
{
    public static function read(Database $database, string $sql, array $parameters, int $limit): array
    {
        $buffered = $database->pdo->getAttribute(PDO::MYSQL_ATTR_USE_BUFFERED_QUERY);
        $database->pdo->setAttribute(PDO::MYSQL_ATTR_USE_BUFFERED_QUERY, false);
        $statement = null;
        try {
            $statement = $database->run($sql, $parameters);
            $rows = [];
            $bytes = 0;
            $hasMore = false;
            while ($row = $statement->fetch()) {
                $length = strlen($row['payload']);
                if (count($rows) >= $limit || ($rows !== [] && $bytes + $length > 2097152)) {
                    $hasMore = true;
                    break;
                }
                $rows[] = $row;
                $bytes += $length;
            }
            return ['rows' => $rows, 'hasMore' => $hasMore];
        } finally {
            $statement?->closeCursor();
            $database->pdo->setAttribute(PDO::MYSQL_ATTR_USE_BUFFERED_QUERY, $buffered);
        }
    }
}
