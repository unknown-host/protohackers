defmodule EchoServer do
  @moduledoc """
  Documentation for `EchoServer`.
  """
def listen(port: port)
  when is_integer(port) and port >= 0 and port <= 65_535
    do
      :gen_tcp.listen(
        port, [:binary, active: false, reuseaddr: true])
end

  def port(listener) do
   :inet.port(listener)
  end

  def accept(lsocket) do
    :gen_tcp.accept(lsocket)
  end

  def echo(socket) do
    case read(socket) do
      {:ok, data} ->
        case write(socket, data) do
          :ok -> echo(socket)
          {:error, reason} -> {:error, reason}
       end

      {:error, :closed} -> {:error, :closed}
      {:error, reason} -> {:error, reason}
    end
  end

  def write(socket, data) do
    :gen_tcp.send(socket,data)
  end

  def read(socket) do
    :gen_tcp.recv(socket, 0)
  end

end
