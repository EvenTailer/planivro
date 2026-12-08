<?php
declare(strict_types=1);

namespace Planivro\Sync;

use InvalidArgumentException;
use Planivro\Shared\ApiError;
use Planivro\Shared\ContentValues as Values;

final class Operation
{
    public static function parse(array $operation): array
    {
        try {
            Values::fields($operation, ['operationId', 'entity', 'id', 'baseRevision', 'deleted', 'data'],
                ['operationId', 'entity', 'id', 'baseRevision', 'deleted', 'data']);
            Values::id($operation['operationId']);
            if (!in_array($operation['entity'], ['task', 'list', 'note', 'occurrence', 'board_order'], true)
                || !is_int($operation['baseRevision']) || $operation['baseRevision'] < 0
                || $operation['baseRevision'] >= PHP_INT_MAX || !is_bool($operation['deleted'])
                || !is_array($operation['data']) || array_is_list($operation['data'])) {
                Values::invalid('Invalid sync operation.');
            }
            Values::id($operation['id'], $operation['entity'] === 'occurrence');
            if (strlen(Values::canonical($operation)) > 600000) {
                Values::invalid('Sync operation is too large.');
            }
            return $operation;
        } catch (InvalidArgumentException $error) {
            throw new ApiError(422, 'invalid_operation', $error->getMessage());
        }
    }
}
